using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Text;

// Build step for Rename-Photos.ps1
//
// Input  1: timezone-boundary-builder GeoJSON (combined-with-oceans-1970.json)
// Input  2: moment-timezone packed rules  (data/packed/latest.json)
// Output  : tzdata.bin  -- gzipped, contains zone names, snapped polygons and
//           UTC-offset transition tables. Consumed by PhotoTime.cs at runtime.
//
// Coordinates are snapped to a fixed grid; adjacent zones share vertices in the
// source data, so they snap identically and borders stay coincident.
class TzBuild
{
    // ---------------- byte-level GeoJSON scanner ----------------

    static int SCALE;
    static Stream src;
    static byte[] buf = new byte[1 << 20];
    static int bufLen, bufPos;
    static long consumed;
    static int peeked = -2;

    const int LBRACK = 91;
    const int RBRACK = 93;
    const int COMMA = 44;
    const int QUOTE = 34;

    static int Next()
    {
        if (bufPos >= bufLen)
        {
            bufLen = src.Read(buf, 0, buf.Length);
            bufPos = 0;
            if (bufLen <= 0) return -1;
        }
        consumed++;
        return buf[bufPos++];
    }

    static int Peek()
    {
        if (peeked == -2) peeked = Next();
        return peeked;
    }

    static int Take()
    {
        if (peeked != -2) { int c = peeked; peeked = -2; return c; }
        return Next();
    }

    static bool SeekPast(string pat)
    {
        int m = 0;
        while (true)
        {
            int c = Take();
            if (c < 0) return false;
            if (c == pat[m]) { m++; if (m == pat.Length) return true; }
            else m = (c == pat[0]) ? 1 : 0;
        }
    }

    static string ReadUntilQuote()
    {
        var sb = new StringBuilder();
        while (true)
        {
            int c = Take();
            if (c < 0 || c == QUOTE) break;
            sb.Append((char)c);
        }
        return sb.ToString();
    }

    static void SkipWs()
    {
        while (true)
        {
            int c = Peek();
            if (c == 32 || c == 10 || c == 13 || c == 9) Take(); else break;
        }
    }

    static double ReadNumber()
    {
        SkipWs();
        var sb = new StringBuilder(24);
        while (true)
        {
            int c = Peek();
            if (c == 45 || c == 43 || c == 46 || c == 101 || c == 69 || (c >= 48 && c <= 57)) sb.Append((char)Take());
            else break;
        }
        return double.Parse(sb.ToString(), CultureInfo.InvariantCulture);
    }

    static void Expect(int ch)
    {
        SkipWs();
        int c = Take();
        if (c != ch) throw new Exception("expected " + ch + " got " + c + " at offset " + consumed);
    }

    static List<int[]> ReadRing()
    {
        var pts = new List<int[]>();
        Expect(LBRACK);
        while (true)
        {
            SkipWs();
            if (Peek() == RBRACK) { Take(); break; }
            Expect(LBRACK);
            double lon = ReadNumber();
            Expect(COMMA);
            double lat = ReadNumber();
            SkipWs();
            while (Peek() == COMMA) { Take(); ReadNumber(); SkipWs(); }   // ignore z / m
            Expect(RBRACK);
            int x = (int)Math.Round(lon * SCALE);
            int y = (int)Math.Round(lat * SCALE);
            if (pts.Count == 0 || pts[pts.Count - 1][0] != x || pts[pts.Count - 1][1] != y)
                pts.Add(new int[] { x, y });
            SkipWs();
            if (Peek() == COMMA) Take();
        }
        while (pts.Count > 1 && pts[pts.Count - 1][0] == pts[0][0] && pts[pts.Count - 1][1] == pts[0][1])
            pts.RemoveAt(pts.Count - 1);       // ring is implicitly closed
        return pts;
    }

    static List<List<int[]>> ReadPolygon()
    {
        var rings = new List<List<int[]>>();
        Expect(LBRACK);
        while (true)
        {
            SkipWs();
            if (Peek() == RBRACK) { Take(); break; }
            rings.Add(ReadRing());
            SkipWs();
            if (Peek() == COMMA) Take();
        }
        return rings;
    }

    static List<List<List<int[]>>> ReadMultiPolygon()
    {
        var polys = new List<List<List<int[]>>>();
        Expect(LBRACK);
        while (true)
        {
            SkipWs();
            if (Peek() == RBRACK) { Take(); break; }
            polys.Add(ReadPolygon());
            SkipWs();
            if (Peek() == COMMA) Take();
        }
        return polys;
    }

    // ---------------- varint output ----------------

    static void WriteVarint(Stream s, uint v)
    {
        while (v >= 0x80) { s.WriteByte((byte)(v | 0x80)); v >>= 7; }
        s.WriteByte((byte)v);
    }

    static void WriteZigZag(Stream s, int v)
    {
        WriteVarint(s, (uint)((v << 1) ^ (v >> 31)));
    }

    static void WriteVarint64(Stream s, ulong v)
    {
        while (v >= 0x80) { s.WriteByte((byte)(v | 0x80)); v >>= 7; }
        s.WriteByte((byte)v);
    }

    static void WriteZigZag64(Stream s, long v)
    {
        WriteVarint64(s, (ulong)((v << 1) ^ (v >> 63)));
    }

    static void WriteStr(Stream s, string v)
    {
        var b = Encoding.UTF8.GetBytes(v);
        WriteVarint(s, (uint)b.Length);
        s.Write(b, 0, b.Length);
    }

    // ---------------- moment-timezone packed rules ----------------

    static int CharToInt(char c)
    {
        int cc = c;
        if (cc > 96) return cc - 87;     // a-z -> 10..35
        if (cc > 64) return cc - 29;     // A-Z -> 36..61
        return cc - 48;                  // 0-9 -> 0..9
    }

    static double UnpackBase60(string s)
    {
        if (s.Length == 0) return 0;
        int i = 0;
        double sign = 1;
        if (s[0] == '-') { i = 1; sign = -1; }
        int dot = s.IndexOf('.');
        string whole = dot < 0 ? s.Substring(i) : s.Substring(i, dot - i);
        string frac = dot < 0 ? "" : s.Substring(dot + 1);
        double outv = 0;
        foreach (char c in whole) outv = 60 * outv + CharToInt(c);
        double mult = 1;
        foreach (char c in frac) { mult /= 60; outv += CharToInt(c) * mult; }
        return outv * sign;
    }

    class Rules
    {
        public long[] Until;      // UTC seconds; Until[i] is when Offset[i] stops applying (n-1 entries)
        public int[] Offset;      // seconds to ADD to UTC to get local time (n entries)
    }

    // Reads a JSON array of strings that follows the given key.
    static List<string> ReadJsonStringArray(string json, string key)
    {
        var res = new List<string>();
        int k = json.IndexOf("\"" + key + "\"", StringComparison.Ordinal);
        if (k < 0) return res;
        int open = json.IndexOf('[', k);
        if (open < 0) return res;
        int i = open + 1;
        while (i < json.Length)
        {
            char c = json[i];
            if (c == ']') break;
            if (c == '"')
            {
                int end = json.IndexOf('"', i + 1);
                res.Add(json.Substring(i + 1, end - i - 1));
                i = end + 1;
            }
            else i++;
        }
        return res;
    }

    static Rules UnpackRules(string packed)
    {
        var parts = packed.Split('|');
        var offRaw = parts[2].Split(' ');
        var idxStr = parts[3];
        var untilRaw = parts[4].Length == 0 ? new string[0] : parts[4].Split(' ');

        int n = idxStr.Length;
        var offsets = new int[n];
        for (int i = 0; i < n; i++)
        {
            int oi = CharToInt(idxStr[i]);
            // moment stores minutes west of UTC; we want seconds to add to UTC
            offsets[i] = -(int)Math.Round(UnpackBase60(offRaw[oi]) * 60.0);
        }

        var until = new long[Math.Max(0, n - 1)];
        double accMs = 0;
        for (int i = 0; i < until.Length; i++)
        {
            accMs = Math.Round(accMs + UnpackBase60(untilRaw[i]) * 60000.0);
            until[i] = (long)Math.Round(accMs / 1000.0);
        }
        return new Rules { Until = until, Offset = offsets };
    }

    // ---------------- main ----------------

    static void Main(string[] args)
    {
        string geoPath = args[0], momentPath = args[1], outPath = args[2];
        SCALE = int.Parse(args[3]);

        var zoneNames = new List<string>();
        var polyZone = new List<int>();
        var polyRings = new List<List<List<int[]>>>();
        long totalPts = 0, droppedPolys = 0;

        using (src = File.OpenRead(geoPath))
        {
            while (SeekPast("\"tzid\":\""))
            {
                string tz = ReadUntilQuote();
                int zi = zoneNames.Count;
                zoneNames.Add(tz);

                if (!SeekPast("\"type\":\"")) break;
                string gt = ReadUntilQuote();
                if (!SeekPast("\"coordinates\":")) break;

                List<List<List<int[]>>> polys;
                if (gt == "MultiPolygon") polys = ReadMultiPolygon();
                else if (gt == "Polygon") { polys = new List<List<List<int[]>>>(); polys.Add(ReadPolygon()); }
                else throw new Exception("unsupported geometry " + gt);

                foreach (var p in polys)
                {
                    if (p.Count == 0 || p[0].Count < 3) { droppedPolys++; continue; }
                    for (int i = p.Count - 1; i >= 1; i--) if (p[i].Count < 3) p.RemoveAt(i);
                    polyZone.Add(zi);
                    polyRings.Add(p);
                    foreach (var r in p) totalPts += r.Count;
                }
            }
        }
        Console.WriteLine("geometry: " + zoneNames.Count + " zones, " + polyZone.Count + " polygons, "
                          + totalPts + " points (dropped " + droppedPolys + " collapsed)");

        // --- rules ---
        string mj = File.ReadAllText(momentPath);
        string tzVersion = "unknown";
        int vk = mj.IndexOf("\"version\"", StringComparison.Ordinal);
        if (vk >= 0)
        {
            int q1 = mj.IndexOf('"', mj.IndexOf(':', vk) + 1);
            int q2 = mj.IndexOf('"', q1 + 1);
            tzVersion = mj.Substring(q1 + 1, q2 - q1 - 1);
        }

        var packedByName = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var z in ReadJsonStringArray(mj, "zones"))
            packedByName[z.Substring(0, z.IndexOf('|'))] = z;

        var linkTarget = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var l in ReadJsonStringArray(mj, "links"))
        {
            var p = l.Split('|');
            if (p.Length >= 2) linkTarget[p[1]] = p[0];
        }
        Console.WriteLine("rules: tzdata " + tzVersion + ", " + packedByName.Count + " zones, " + linkTarget.Count + " links");

        var rules = new Rules[zoneNames.Count];
        var missing = new List<string>();
        int transTotal = 0;
        for (int i = 0; i < zoneNames.Count; i++)
        {
            string name = zoneNames[i];
            string packed;
            if (!packedByName.TryGetValue(name, out packed))
            {
                string canon;
                if (linkTarget.TryGetValue(name, out canon)) packedByName.TryGetValue(canon, out packed);
            }
            if (packed == null) { missing.Add(name); rules[i] = new Rules { Until = new long[0], Offset = new int[] { 0 } }; continue; }
            rules[i] = UnpackRules(packed);
            transTotal += rules[i].Offset.Length;
        }
        if (missing.Count > 0) Console.WriteLine("WARNING: no rules for " + missing.Count + " zones: " + string.Join(", ", missing.ToArray()));
        else Console.WriteLine("rules matched for all " + zoneNames.Count + " zones, " + transTotal + " transitions");

        // --- write ---
        var ms = new MemoryStream();
        ms.Write(Encoding.ASCII.GetBytes("TZBD"), 0, 4);
        ms.WriteByte(2);
        WriteStr(ms, tzVersion);
        WriteVarint(ms, (uint)SCALE);

        WriteVarint(ms, (uint)zoneNames.Count);
        foreach (var n in zoneNames) WriteStr(ms, n);

        WriteVarint(ms, (uint)polyZone.Count);
        for (int i = 0; i < polyZone.Count; i++)
        {
            var rings = polyRings[i];
            int minX = int.MaxValue, minY = int.MaxValue, maxX = int.MinValue, maxY = int.MinValue;
            foreach (var pt in rings[0])
            {
                if (pt[0] < minX) minX = pt[0];
                if (pt[0] > maxX) maxX = pt[0];
                if (pt[1] < minY) minY = pt[1];
                if (pt[1] > maxY) maxY = pt[1];
            }
            WriteVarint(ms, (uint)polyZone[i]);
            WriteZigZag(ms, minX);
            WriteZigZag(ms, minY);
            WriteVarint(ms, (uint)(maxX - minX));
            WriteVarint(ms, (uint)(maxY - minY));
            WriteVarint(ms, (uint)rings.Count);
            foreach (var r in rings)
            {
                WriteVarint(ms, (uint)r.Count);
                int px = 0, py = 0;
                foreach (var pt in r)
                {
                    WriteZigZag(ms, pt[0] - px);
                    WriteZigZag(ms, pt[1] - py);
                    px = pt[0];
                    py = pt[1];
                }
            }
        }

        for (int i = 0; i < zoneNames.Count; i++)
        {
            var r = rules[i];
            WriteVarint(ms, (uint)r.Offset.Length);
            int prev = 0;
            foreach (var o in r.Offset) { WriteZigZag(ms, o - prev); prev = o; }
            long pu = 0;
            foreach (var u in r.Until) { WriteZigZag64(ms, u - pu); pu = u; }
        }

        Console.WriteLine("raw:     " + ms.Length.ToString("N0") + " bytes");
        var arr = ms.ToArray();
        using (var fs = File.Create(outPath))
        using (var gz = new GZipStream(fs, CompressionLevel.Optimal))
            gz.Write(arr, 0, arr.Length);
        Console.WriteLine("gzipped: " + new FileInfo(outPath).Length.ToString("N0") + " bytes -> " + outPath);
    }
}
