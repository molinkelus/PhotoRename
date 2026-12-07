// PhotoTime.cs -- helper library for Rename-Photos.ps1
//
// Reads capture time and GPS coordinates out of JPEG / TIFF / DNG / HEIC / HEIF
// (and optionally MP4 / MOV), looks up the IANA timezone that the coordinates
// fall into, and converts the capture instant to local wall-clock time at that
// location.
//
// No external dependencies: only the .NET Framework that ships with Windows.
// Timezone geometry and DST rules come from tzdata.bin (see build/TzBuild.cs).

using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Text;

namespace PhotoTime
{
    // ============================================================== messages

    /// <summary>
    /// Teksty widoczne dla uzytkownika. Domyslnie angielskie; warstwa
    /// PowerShella podmienia je na inny jezyk przez Set(). Biblioteka uzyta
    /// sama, bez skryptu, mowi po angielsku i nic jej nie brakuje.
    /// </summary>
    public static class Msg
    {
        static readonly Dictionary<string, string> Texts = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            { "tz.badSignature",    "tzdata.bin: wrong file signature" },
            { "tz.badVersion",      "tzdata.bin: unsupported version {0}" },
            { "exif.truncated",     "truncated TIFF header" },
            { "exif.byteOrder",     "bad TIFF byte-order mark" },
            { "exif.pastEnd",       "read past the end of the data" },
            { "file.tooSmall",      "file too small" },
            { "file.unknownFormat", "unknown file format" },
            { "err.noZone",         "no time zone for these coordinates" },
            { "err.noGps",          "no GPS coordinates in the file" },
            { "err.noDate",         "no capture date in the file" },
            { "err.videoNoGps",     "video without GPS coordinates; no way to tell which local time applies" },
            { "note.assumedZone",   "no camera offset tag; assumed the clock was already set to {0}" },
            { "note.clockVsPlace",  "camera clock was on {0}, the location is on {1}" },
            { "note.usedOffset",    "no GPS; used the camera clock offset" },
            { "note.asRecorded",    "no GPS and no offset tag; used DateTimeOriginal unchanged" },
        };

        /// <summary>Podmienia jeden tekst. Nieznany klucz jest ignorowany,
        /// zeby starsza wersja biblioteki nie wywrocila nowszego skryptu.</summary>
        public static void Set(string key, string text)
        {
            if (string.IsNullOrEmpty(key) || text == null) return;
            if (Texts.ContainsKey(key)) Texts[key] = text;
        }

        public static string Get(string key, params object[] args)
        {
            string s;
            if (!Texts.TryGetValue(key, out s)) return key;
            return args == null || args.Length == 0
                ? s
                : string.Format(CultureInfo.InvariantCulture, s, args);
        }
    }

    // ================================================================= TzDb

    public class TzDb
    {
        public string TzVersion { get; private set; }
        public int Scale { get; private set; }
        public string[] ZoneNames { get; private set; }
        public int PolygonCount { get { return _polyZone.Length; } }

        int[] _polyZone;
        int[] _minX, _minY, _maxX, _maxY;
        int[][][] _rings;          // [poly][ring][x0,y0,x1,y1,...]
        long[][] _until;           // [zone][i]  UTC seconds, i in 0..n-2
        int[][] _offset;           // [zone][i]  seconds to ADD to UTC
        Dictionary<string, int> _zoneIndex;

        // ---- varint reader over a byte[] ----
        byte[] _d;
        int _p;

        uint RdVarint()
        {
            uint result = 0;
            int shift = 0;
            while (true)
            {
                byte b = _d[_p++];
                result |= (uint)(b & 0x7F) << shift;
                if ((b & 0x80) == 0) break;
                shift += 7;
            }
            return result;
        }

        ulong RdVarint64()
        {
            ulong result = 0;
            int shift = 0;
            while (true)
            {
                byte b = _d[_p++];
                result |= (ulong)(b & 0x7F) << shift;
                if ((b & 0x80) == 0) break;
                shift += 7;
            }
            return result;
        }

        int RdZigZag()
        {
            uint v = RdVarint();
            return (int)(v >> 1) ^ -(int)(v & 1);
        }

        long RdZigZag64()
        {
            ulong v = RdVarint64();
            return (long)(v >> 1) ^ -(long)(v & 1);
        }

        string RdStr()
        {
            int len = (int)RdVarint();
            string s = Encoding.UTF8.GetString(_d, _p, len);
            _p += len;
            return s;
        }

        public static TzDb Load(string path)
        {
            byte[] raw;
            using (var fs = File.OpenRead(path))
            using (var gz = new GZipStream(fs, CompressionMode.Decompress))
            using (var ms = new MemoryStream())
            {
                var buf = new byte[1 << 16];
                int n;
                while ((n = gz.Read(buf, 0, buf.Length)) > 0) ms.Write(buf, 0, n);
                raw = ms.ToArray();
            }

            var db = new TzDb();
            db._d = raw;
            db._p = 0;
            if (raw.Length < 5 || raw[0] != 'T' || raw[1] != 'Z' || raw[2] != 'B' || raw[3] != 'D')
                throw new InvalidDataException(Msg.Get("tz.badSignature"));
            db._p = 4;
            int ver = raw[db._p++];
            if (ver != 2) throw new InvalidDataException(Msg.Get("tz.badVersion", ver));

            db.TzVersion = db.RdStr();
            db.Scale = (int)db.RdVarint();

            int zoneCount = (int)db.RdVarint();
            db.ZoneNames = new string[zoneCount];
            db._zoneIndex = new Dictionary<string, int>(zoneCount, StringComparer.OrdinalIgnoreCase);
            for (int i = 0; i < zoneCount; i++)
            {
                db.ZoneNames[i] = db.RdStr();
                db._zoneIndex[db.ZoneNames[i]] = i;
            }

            int polyCount = (int)db.RdVarint();
            db._polyZone = new int[polyCount];
            db._minX = new int[polyCount];
            db._minY = new int[polyCount];
            db._maxX = new int[polyCount];
            db._maxY = new int[polyCount];
            db._rings = new int[polyCount][][];
            for (int i = 0; i < polyCount; i++)
            {
                db._polyZone[i] = (int)db.RdVarint();
                int mnx = db.RdZigZag();
                int mny = db.RdZigZag();
                db._minX[i] = mnx;
                db._minY[i] = mny;
                db._maxX[i] = mnx + (int)db.RdVarint();
                db._maxY[i] = mny + (int)db.RdVarint();
                int ringCount = (int)db.RdVarint();
                var rings = new int[ringCount][];
                for (int r = 0; r < ringCount; r++)
                {
                    int pc = (int)db.RdVarint();
                    var arr = new int[pc * 2];
                    int px = 0, py = 0;
                    for (int k = 0; k < pc; k++)
                    {
                        px += db.RdZigZag();
                        py += db.RdZigZag();
                        arr[2 * k] = px;
                        arr[2 * k + 1] = py;
                    }
                    rings[r] = arr;
                }
                db._rings[i] = rings;
            }

            db._until = new long[zoneCount][];
            db._offset = new int[zoneCount][];
            for (int z = 0; z < zoneCount; z++)
            {
                int n2 = (int)db.RdVarint();
                var offs = new int[n2];
                int prev = 0;
                for (int i = 0; i < n2; i++) { prev += db.RdZigZag(); offs[i] = prev; }
                var unt = new long[Math.Max(0, n2 - 1)];
                long pu = 0;
                for (int i = 0; i < unt.Length; i++) { pu += db.RdZigZag64(); unt[i] = pu; }
                db._offset[z] = offs;
                db._until[z] = unt;
            }

            db._d = null;   // release the decompressed buffer
            return db;
        }

        static bool RingContains(int[] r, double x, double y)
        {
            bool inside = false;
            int n = r.Length / 2;
            for (int i = 0, j = n - 1; i < n; j = i++)
            {
                double xi = r[2 * i], yi = r[2 * i + 1];
                double xj = r[2 * j], yj = r[2 * j + 1];
                if (((yi > y) != (yj > y)) && (x < (xj - xi) * (y - yi) / (yj - yi) + xi))
                    inside = !inside;
            }
            return inside;
        }

        /// <summary>Index of the timezone containing the point, or -1.</summary>
        public int FindZoneIndex(double lat, double lon)
        {
            while (lon > 180.0) lon -= 360.0;
            while (lon < -180.0) lon += 360.0;
            double x = lon * Scale, y = lat * Scale;

            for (int i = 0; i < _polyZone.Length; i++)
            {
                if (x < _minX[i] || x > _maxX[i] || y < _minY[i] || y > _maxY[i]) continue;
                var rings = _rings[i];
                if (!RingContains(rings[0], x, y)) continue;
                bool inHole = false;
                for (int h = 1; h < rings.Length; h++)
                    if (RingContains(rings[h], x, y)) { inHole = true; break; }
                if (!inHole) return _polyZone[i];
            }
            return -1;
        }

        public int ZoneIndexByName(string name)
        {
            int i;
            return _zoneIndex.TryGetValue(name, out i) ? i : -1;
        }

        /// <summary>Seconds to add to UTC to get local time in that zone, at that instant.</summary>
        public int OffsetForIndex(int zoneIdx, long utcSeconds)
        {
            var u = _until[zoneIdx];
            var o = _offset[zoneIdx];
            int lo = 0, hi = u.Length;
            while (lo < hi)
            {
                int mid = (lo + hi) / 2;
                if (utcSeconds < u[mid]) hi = mid; else lo = mid + 1;
            }
            return o[lo];
        }

        /// <summary>Best-effort inverse: interpret a local wall clock in that zone.</summary>
        public long UtcFromLocalIndex(int zoneIdx, long localSeconds)
        {
            int off = OffsetForIndex(zoneIdx, localSeconds);
            long utc = localSeconds - off;
            int off2 = OffsetForIndex(zoneIdx, utc);
            return localSeconds - off2;
        }
    }

    // ============================================================= raw tags

    public class RawTags
    {
        public string Make, Model;
        public string DateTimeOriginal, DateTimeDigitized, DateTime;
        public string SubSecTimeOriginal;
        public string OffsetTimeOriginal, OffsetTime, OffsetTimeDigitized;
        public double? Lat, Lon;
        public string GpsDateStamp;
        public double[] GpsTimeStamp;
        public long? ContainerUtcSeconds;    // MP4/MOV mvhd creation time
        public string Kind = "unknown";
    }

    // ============================================================ TIFF/EXIF

    class TiffReader
    {
        byte[] d;
        int baseOff;
        bool le;

        public TiffReader(byte[] data, int tiffStart)
        {
            d = data;
            baseOff = tiffStart;
            if (tiffStart + 8 > d.Length) throw new InvalidDataException(Msg.Get("exif.truncated"));
            if (d[tiffStart] == 0x49 && d[tiffStart + 1] == 0x49) le = true;
            else if (d[tiffStart] == 0x4D && d[tiffStart + 1] == 0x4D) le = false;
            else throw new InvalidDataException(Msg.Get("exif.byteOrder"));
        }

        ushort U16(int o)
        {
            if (o < 0 || o + 2 > d.Length) throw new InvalidDataException(Msg.Get("exif.pastEnd"));
            return le ? (ushort)(d[o] | (d[o + 1] << 8)) : (ushort)((d[o] << 8) | d[o + 1]);
        }

        uint U32(int o)
        {
            if (o < 0 || o + 4 > d.Length) throw new InvalidDataException(Msg.Get("exif.pastEnd"));
            return le
                ? (uint)(d[o] | (d[o + 1] << 8) | (d[o + 2] << 16) | (d[o + 3] << 24))
                : (uint)((d[o] << 24) | (d[o + 1] << 16) | (d[o + 2] << 8) | d[o + 3]);
        }

        static readonly int[] TypeSize = { 0, 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8 };

        struct Entry
        {
            public int Type, Count, ValueAt;
        }

        Dictionary<int, Entry> ReadIfd(int ifdOff, out int nextIfd)
        {
            var res = new Dictionary<int, Entry>();
            nextIfd = 0;
            int p = baseOff + ifdOff;
            int count = U16(p);
            p += 2;
            for (int i = 0; i < count; i++, p += 12)
            {
                int tag = U16(p);
                int type = U16(p + 2);
                int cnt = (int)U32(p + 4);
                if (type <= 0 || type >= TypeSize.Length) continue;
                long size = (long)TypeSize[type] * cnt;
                if (size < 0 || cnt < 0) continue;
                int at = size <= 4 ? p + 8 : baseOff + (int)U32(p + 8);
                if (at < 0 || at + size > d.Length) continue;
                res[tag] = new Entry { Type = type, Count = cnt, ValueAt = at };
            }
            try { nextIfd = (int)U32(p); } catch { nextIfd = 0; }
            return res;
        }

        string Str(Dictionary<int, Entry> ifd, int tag)
        {
            Entry e;
            if (!ifd.TryGetValue(tag, out e)) return null;
            if (e.Type != 2 && e.Type != 1 && e.Type != 7) return null;
            int len = e.Count;
            while (len > 0 && d[e.ValueAt + len - 1] == 0) len--;
            if (len <= 0) return null;
            return Encoding.ASCII.GetString(d, e.ValueAt, len).Trim();
        }

        double[] Rationals(Dictionary<int, Entry> ifd, int tag, int want)
        {
            Entry e;
            if (!ifd.TryGetValue(tag, out e)) return null;
            if (e.Type != 5 && e.Type != 10) return null;
            if (e.Count < want) return null;
            var res = new double[want];
            for (int i = 0; i < want; i++)
            {
                int o = e.ValueAt + i * 8;
                if (e.Type == 5)
                {
                    uint num = U32(o), den = U32(o + 4);
                    res[i] = den == 0 ? 0 : (double)num / den;
                }
                else
                {
                    int num = (int)U32(o), den = (int)U32(o + 4);
                    res[i] = den == 0 ? 0 : (double)num / den;
                }
            }
            return res;
        }

        public void Fill(RawTags t)
        {
            int next;
            var ifd0 = ReadIfd((int)U32(baseOff + 4), out next);

            t.Make = Str(ifd0, 0x010F);
            t.Model = Str(ifd0, 0x0110);
            t.DateTime = Str(ifd0, 0x0132);

            Entry e;
            // A damaged sub-IFD must not cost us the tags we already have.
            if (ifd0.TryGetValue(0x8769, out e))
            {
                try
                {
                    var exif = ReadIfd((int)U32(e.ValueAt), out next);
                    t.DateTimeOriginal = Str(exif, 0x9003);
                    t.DateTimeDigitized = Str(exif, 0x9004);
                    t.SubSecTimeOriginal = Str(exif, 0x9291);
                    t.OffsetTimeOriginal = Str(exif, 0x9011);
                    t.OffsetTime = Str(exif, 0x9010);
                    t.OffsetTimeDigitized = Str(exif, 0x9012);
                }
                catch (InvalidDataException) { }
            }

            if (ifd0.TryGetValue(0x8825, out e))
            {
                try
                {
                    var gps = ReadIfd((int)U32(e.ValueAt), out next);
                    string latRef = Str(gps, 0x0001), lonRef = Str(gps, 0x0003);
                    var lat = Rationals(gps, 0x0002, 3);
                    var lon = Rationals(gps, 0x0004, 3);
                    if (lat != null && lon != null)
                    {
                        double la = lat[0] + lat[1] / 60.0 + lat[2] / 3600.0;
                        double lo = lon[0] + lon[1] / 60.0 + lon[2] / 3600.0;
                        if (latRef != null && latRef.StartsWith("S", StringComparison.OrdinalIgnoreCase)) la = -la;
                        if (lonRef != null && lonRef.StartsWith("W", StringComparison.OrdinalIgnoreCase)) lo = -lo;
                        if (Math.Abs(la) <= 90.0 && Math.Abs(lo) <= 180.0 && !(la == 0.0 && lo == 0.0))
                        {
                            t.Lat = la;
                            t.Lon = lo;
                        }
                    }
                    t.GpsDateStamp = Str(gps, 0x001D);
                    t.GpsTimeStamp = Rationals(gps, 0x0007, 3);
                }
                catch (InvalidDataException) { }
            }
        }
    }

    // ============================================================== readers

    public static class MediaReader
    {
        const int MaxExifScan = 8 * 1024 * 1024;

        public static RawTags Read(string path)
        {
            using (var fs = File.OpenRead(path))
            {
                var head = new byte[16];
                int got = fs.Read(head, 0, head.Length);
                if (got < 12) throw new InvalidDataException(Msg.Get("file.tooSmall"));
                fs.Position = 0;

                if (head[0] == 0xFF && head[1] == 0xD8) return ReadJpeg(fs);
                if ((head[0] == 0x49 && head[1] == 0x49 && head[2] == 0x2A) ||
                    (head[0] == 0x4D && head[1] == 0x4D && head[3] == 0x2A)) return ReadTiff(fs);
                if (head[4] == 'f' && head[5] == 't' && head[6] == 'y' && head[7] == 'p')
                {
                    string brand = Encoding.ASCII.GetString(head, 8, 4);
                    if (brand.StartsWith("hei") || brand.StartsWith("hev") || brand.StartsWith("mif") ||
                        brand.StartsWith("msf") || brand.StartsWith("avi"))
                        return ReadHeif(fs);
                    return ReadIsoVideo(fs);
                }
                throw new InvalidDataException(Msg.Get("file.unknownFormat"));
            }
        }

        // ---------------- JPEG ----------------

        static RawTags ReadJpeg(FileStream fs)
        {
            var t = new RawTags { Kind = "JPEG" };
            fs.Position = 2;                     // past SOI

            while (fs.Position < fs.Length)
            {
                int b = fs.ReadByte();
                if (b < 0) break;
                if (b != 0xFF) continue;
                int marker;
                do { marker = fs.ReadByte(); } while (marker == 0xFF);
                if (marker < 0) break;
                if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;
                if (marker == 0xDA || marker == 0xD9) break;    // start of scan / end of image

                int hi = fs.ReadByte(), lo = fs.ReadByte();
                if (hi < 0 || lo < 0) break;
                int len = (hi << 8 | lo) - 2;
                if (len < 0) break;

                if (marker == 0xE1 && len > 6)
                {
                    var seg = new byte[len];
                    if (fs.Read(seg, 0, len) != len) break;
                    if (seg[0] == 'E' && seg[1] == 'x' && seg[2] == 'i' && seg[3] == 'f' && seg[4] == 0)
                    {
                        new TiffReader(seg, 6).Fill(t);
                        return t;
                    }
                }
                else
                {
                    fs.Position += len;
                }
            }
            return t;
        }

        // ---------------- TIFF / DNG ----------------

        static RawTags ReadTiff(FileStream fs)
        {
            var t = new RawTags { Kind = "TIFF/DNG" };
            int len = (int)Math.Min(fs.Length, MaxExifScan);
            var buf = new byte[len];
            ReadFully(fs, buf, 0, len);
            new TiffReader(buf, 0).Fill(t);
            return t;
        }

        // ---------------- ISO base media (HEIC / HEIF / AVIF) ----------------

        struct Box
        {
            public string Type;
            public long Start;      // first byte of payload
            public long End;        // one past last byte of payload
        }

        static List<Box> Boxes(FileStream fs, long from, long to)
        {
            var res = new List<Box>();
            long p = from;
            while (p + 8 <= to)
            {
                fs.Position = p;
                var h = new byte[8];
                if (fs.Read(h, 0, 8) != 8) break;
                long size = (long)h[0] << 24 | (long)h[1] << 16 | (long)h[2] << 8 | h[3];
                string type = Encoding.ASCII.GetString(h, 4, 4);
                long payload = p + 8;
                if (size == 1)
                {
                    var h2 = new byte[8];
                    if (fs.Read(h2, 0, 8) != 8) break;
                    size = 0;
                    for (int i = 0; i < 8; i++) size = (size << 8) | h2[i];
                    payload = p + 16;
                }
                else if (size == 0) size = to - p;
                if (size < 8 || p + size > to) { res.Add(new Box { Type = type, Start = payload, End = to }); break; }
                res.Add(new Box { Type = type, Start = payload, End = p + size });
                p += size;
            }
            return res;
        }

        static Box? Find(List<Box> boxes, string type)
        {
            foreach (var b in boxes) if (b.Type == type) return b;
            return null;
        }

        static byte[] Slice(FileStream fs, long off, int len)
        {
            var buf = new byte[len];
            fs.Position = off;
            ReadFully(fs, buf, 0, len);
            return buf;
        }

        static void ReadFully(Stream s, byte[] buf, int off, int len)
        {
            int done = 0;
            while (done < len)
            {
                int n = s.Read(buf, off + done, len - done);
                if (n <= 0) throw new EndOfStreamException();
                done += n;
            }
        }

        static uint BE(byte[] b, int o, int n)
        {
            uint v = 0;
            for (int i = 0; i < n; i++) v = (v << 8) | b[o + i];
            return v;
        }

        static RawTags ReadHeif(FileStream fs)
        {
            var t = new RawTags { Kind = "HEIF/HEIC" };
            var top = Boxes(fs, 0, fs.Length);
            var meta = Find(top, "meta");
            if (meta == null) return t;

            // meta is a FullBox: skip version + flags
            var metaKids = Boxes(fs, meta.Value.Start + 4, meta.Value.End);

            int exifItemId = -1;
            var iinf = Find(metaKids, "iinf");
            if (iinf != null)
            {
                var hdr = Slice(fs, iinf.Value.Start, 4);
                int ver = hdr[0];
                long p = iinf.Value.Start + 4 + (ver == 0 ? 2 : 4);
                foreach (var infe in Boxes(fs, p, iinf.Value.End))
                {
                    if (infe.Type != "infe") continue;
                    int need = (int)Math.Min(infe.End - infe.Start, 32);
                    if (need < 12) continue;
                    var b = Slice(fs, infe.Start, need);
                    int iv = b[0];
                    int q = 4;
                    int id;
                    if (iv < 2) continue;                     // no item_type before v2
                    if (iv == 2) { id = (int)BE(b, q, 2); q += 2; }
                    else { id = (int)BE(b, q, 4); q += 4; }
                    q += 2;                                    // item_protection_index
                    if (q + 4 > need) continue;
                    string itype = Encoding.ASCII.GetString(b, q, 4);
                    if (itype == "Exif") { exifItemId = id; break; }
                }
            }
            if (exifItemId < 0) return t;

            var iloc = Find(metaKids, "iloc");
            if (iloc == null) return t;

            long exifOff = -1, exifLen = 0;
            {
                int need = (int)Math.Min(iloc.Value.End - iloc.Value.Start, 1 << 20);
                var b = Slice(fs, iloc.Value.Start, need);
                int ver = b[0];
                int p = 4;
                int offSize = b[p] >> 4, lenSize = b[p] & 0xF;
                p++;
                int baseSize = b[p] >> 4, idxSize = (ver == 1 || ver == 2) ? (b[p] & 0xF) : 0;
                p++;
                int itemCount;
                if (ver < 2) { itemCount = (int)BE(b, p, 2); p += 2; }
                else { itemCount = (int)BE(b, p, 4); p += 4; }

                for (int i = 0; i < itemCount && p < need; i++)
                {
                    int id;
                    if (ver < 2) { id = (int)BE(b, p, 2); p += 2; }
                    else { id = (int)BE(b, p, 4); p += 4; }
                    if (ver == 1 || ver == 2) p += 2;          // construction_method
                    p += 2;                                    // data_reference_index
                    long baseOffset = baseSize > 0 ? BE(b, p, baseSize) : 0;
                    p += baseSize;
                    int extents = (int)BE(b, p, 2);
                    p += 2;
                    for (int x = 0; x < extents; x++)
                    {
                        if (idxSize > 0) p += idxSize;
                        long eo = offSize > 0 ? BE(b, p, offSize) : 0;
                        p += offSize;
                        long el = lenSize > 0 ? BE(b, p, lenSize) : 0;
                        p += lenSize;
                        if (id == exifItemId && exifOff < 0) { exifOff = baseOffset + eo; exifLen = el; }
                    }
                }
            }
            if (exifOff < 0 || exifLen < 8 || exifOff + exifLen > fs.Length) return t;

            var blob = Slice(fs, exifOff, (int)Math.Min(exifLen, MaxExifScan));
            // ExifDataBlock starts with a 4-byte header offset; be tolerant and
            // locate the TIFF byte-order mark within the first few bytes.
            int tiffAt = -1;
            for (int i = 0; i < Math.Min(blob.Length - 4, 64); i++)
            {
                if ((blob[i] == 0x49 && blob[i + 1] == 0x49 && blob[i + 2] == 0x2A && blob[i + 3] == 0x00) ||
                    (blob[i] == 0x4D && blob[i + 1] == 0x4D && blob[i + 2] == 0x00 && blob[i + 3] == 0x2A))
                { tiffAt = i; break; }
            }
            if (tiffAt < 0) return t;
            new TiffReader(blob, tiffAt).Fill(t);
            return t;
        }

        // ---------------- MP4 / MOV ----------------

        static readonly DateTime Epoch1904 = new DateTime(1904, 1, 1, 0, 0, 0, DateTimeKind.Utc);

        static RawTags ReadIsoVideo(FileStream fs)
        {
            var t = new RawTags { Kind = "MP4/MOV" };
            var top = Boxes(fs, 0, fs.Length);
            var moov = Find(top, "moov");
            if (moov == null) return t;
            var kids = Boxes(fs, moov.Value.Start, moov.Value.End);

            var mvhd = Find(kids, "mvhd");
            if (mvhd != null)
            {
                int need = (int)Math.Min(mvhd.Value.End - mvhd.Value.Start, 64);
                if (need >= 20)
                {
                    var b = Slice(fs, mvhd.Value.Start, need);
                    int ver = b[0];
                    long created = ver == 1 ? (long)BE(b, 4, 4) << 32 | BE(b, 8, 4) : BE(b, 4, 4);
                    if (created > 0)
                    {
                        var utc = Epoch1904.AddSeconds(created);
                        if (utc.Year > 1990 && utc.Year < 2100)
                            t.ContainerUtcSeconds = (long)(utc - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
                    }
                }
            }

            var udta = Find(kids, "udta");
            if (udta != null)
            {
                var udtaKids = Boxes(fs, udta.Value.Start, udta.Value.End);
                foreach (var box in udtaKids)
                {
                    // "\xA9xyz" holds an ISO 6709 location string
                    if (IsQtBox(box.Type, 'x', 'y', 'z'))
                    {
                        int need = (int)Math.Min(box.End - box.Start, 128);
                        if (need < 6) continue;
                        var b = Slice(fs, box.Start, need);
                        string s = Encoding.ASCII.GetString(b, 4, need - 4);   // skip size+language
                        ParseIso6709(s, t);
                    }
                    // "\xA9mod" i "\xA9mak" to klasyczne pudelka QuickTime z nazwa
                    // urzadzenia i producenta.
                    else if (IsQtBox(box.Type, 'm', 'o', 'd')) { if (t.Model == null) t.Model = ReadQtText(fs, box); }
                    else if (IsQtBox(box.Type, 'm', 'a', 'k')) { if (t.Make == null) t.Make = ReadQtText(fs, box); }
                    // Samsung chowa model w "smta/mdln" - stoi tam oznaczenie handlowe
                    // (np. SM-A546B), czyli dokladnie to, co w EXIF-ie zdjec z tego telefonu.
                    // Lezacy obok "auth" ma nazwe marketingowa ("Galaxy A54 5G"), ale to
                    // pole autora, wiec w innych plikach moze zawierac cokolwiek.
                    else if (box.Type == "smta")
                    {
                        foreach (var inner in Boxes(fs, box.Start + 4, box.End))
                        {
                            if (inner.Type == "mdln" && t.Model == null) t.Model = ReadBoxText(fs, inner);
                        }
                    }
                }
                var udtaMeta = Find(udtaKids, "meta");
                if (udtaMeta != null) ReadQuickTimeMeta(fs, udtaMeta.Value, t);
            }

            // iPhone trzyma te same klucze w "moov/meta", bez posrednictwa "udta".
            var moovMeta = Find(kids, "meta");
            if (moovMeta != null) ReadQuickTimeMeta(fs, moovMeta.Value, t);
            return t;
        }

        /// <summary>
        /// Pudelko "meta" w wariancie QuickTime: nazwy kluczy leza w "keys", wartosci
        /// w "ilst", a wiaze je numer porzadkowy wpisany w miejsce typu pudelka.
        /// Tak Android zapisuje "com.android.model", a iOS "com.apple.quicktime.model".
        /// </summary>
        static void ReadQuickTimeMeta(FileStream fs, Box meta, RawTags t)
        {
            long start = meta.Start;
            // Wariant ISO ma na poczatku 4 bajty version+flags, wariant QuickTime nie ma.
            // Poznajemy to po tym, na ktorej pozycji stoi typ pierwszego pudelka wewnatrz.
            var probe = Slice(fs, start, (int)Math.Min(meta.End - start, 16));
            if (probe.Length >= 12 && !LooksLikeBoxType(probe, 4) && LooksLikeBoxType(probe, 8)) start += 4;

            var kids = Boxes(fs, start, meta.End);
            var keysBox = Find(kids, "keys");
            var ilst = Find(kids, "ilst");
            if (keysBox == null || ilst == null) return;

            var keys = new List<string>();
            {
                int need = (int)Math.Min(keysBox.Value.End - keysBox.Value.Start, 64 * 1024);
                if (need < 8) return;
                var b = Slice(fs, keysBox.Value.Start, need);
                int count = (int)BE(b, 4, 4);                    // po 4 bajtach version+flags
                int p = 8;
                for (int i = 0; i < count && p + 8 <= need; i++)
                {
                    int size = (int)BE(b, p, 4);
                    if (size < 8 || p + size > need) break;
                    keys.Add(Encoding.UTF8.GetString(b, p + 8, size - 8));   // za 4-bajtowa przestrzenia nazw
                    p += size;
                }
            }
            if (keys.Count == 0) return;

            foreach (var item in Boxes(fs, ilst.Value.Start, ilst.Value.End))
            {
                // Typ pudelka to numer klucza zapisany binarnie, wiec czytamy go z pliku,
                // a nie z Box.Type, gdzie po dekodowaniu ASCII zostalyby smieci.
                if (item.Start < 4) continue;
                int index = (int)BE(Slice(fs, item.Start - 4, 4), 0, 4);
                if (index < 1 || index > keys.Count) continue;
                string key = keys[index - 1];
                bool isModel = key.EndsWith(".model", StringComparison.OrdinalIgnoreCase);
                bool isMake = key.EndsWith(".manufacturer", StringComparison.OrdinalIgnoreCase)
                           || key.EndsWith(".make", StringComparison.OrdinalIgnoreCase);
                if (!isModel && !isMake) continue;

                foreach (var d in Boxes(fs, item.Start, item.End))
                {
                    if (d.Type != "data") continue;
                    int need = (int)Math.Min(d.End - d.Start, 256);
                    if (need <= 8) continue;
                    var b = Slice(fs, d.Start, need);
                    if (BE(b, 0, 4) != 1) continue;             // 1 = tekst UTF-8
                    string val = CleanText(Encoding.UTF8.GetString(b, 8, need - 8));
                    if (val == null) continue;
                    if (isModel && t.Model == null) t.Model = val;
                    if (isMake && t.Make == null) t.Make = val;
                    break;
                }
            }
        }

        // Pudelka QuickTime zaczynaja sie bajtem 0xA9, ktory po dekodowaniu ASCII
        // nie jest juz rozpoznawalny - porownujemy wiec tylko trzy ostatnie znaki.
        static bool IsQtBox(string type, char a, char b, char c)
        {
            return type.Length == 4 && type[1] == a && type[2] == b && type[3] == c;
        }

        static bool LooksLikeBoxType(byte[] b, int off)
        {
            if (off + 4 > b.Length) return false;
            for (int i = off; i < off + 4; i++)
                if (b[i] < 0x20 || b[i] > 0x7E) return false;
            return true;
        }

        static string CleanText(string s)
        {
            if (s == null) return null;
            int zero = s.IndexOf('\0');
            if (zero >= 0) s = s.Substring(0, zero);
            s = s.Trim();
            return s.Length == 0 ? null : s;
        }

        // Tekst w pudelku QuickTime poprzedzaja 2 bajty dlugosci i 2 bajty kodu jezyka.
        static string ReadQtText(FileStream fs, Box box)
        {
            int need = (int)Math.Min(box.End - box.Start, 256);
            if (need < 5) return null;
            var b = Slice(fs, box.Start, need);
            int len = (int)BE(b, 0, 2);
            if (len <= 0 || len > need - 4) len = need - 4;
            return CleanText(Encoding.UTF8.GetString(b, 4, len));
        }

        static string ReadBoxText(FileStream fs, Box box)
        {
            int need = (int)Math.Min(box.End - box.Start, 256);
            if (need <= 0) return null;
            return CleanText(Encoding.UTF8.GetString(Slice(fs, box.Start, need), 0, need));
        }

        static void ParseIso6709(string s, RawTags t)
        {
            var nums = new List<double>();
            int i = 0;
            while (i < s.Length && nums.Count < 3)
            {
                if (s[i] == '+' || s[i] == '-')
                {
                    int j = i + 1;
                    while (j < s.Length && (char.IsDigit(s[j]) || s[j] == '.')) j++;
                    double v;
                    if (double.TryParse(s.Substring(i, j - i), NumberStyles.Float, CultureInfo.InvariantCulture, out v))
                        nums.Add(v);
                    i = j;
                }
                else i++;
            }
            if (nums.Count >= 2 && Math.Abs(nums[0]) <= 90 && Math.Abs(nums[1]) <= 180 && !(nums[0] == 0 && nums[1] == 0))
            {
                t.Lat = nums[0];
                t.Lon = nums[1];
            }
        }
    }

    // ============================================================== resolve

    public class Resolved
    {
        public string Kind;
        public string Make, Model;

        public bool Ok;
        public string Error;

        public DateTime Local;              // final local wall clock the name is built from
        public string Zone;                 // IANA zone the Local value is expressed in, or null
        public string LocationZone;         // IANA zone the coordinates fall into, or null
        public int OffsetSeconds;           // offset that Local is expressed in
        public string TimeSource;           // how Local was derived
        public string Note;                 // caveats worth showing

        public double? Lat, Lon;
        public int? CameraOffsetSeconds;    // offset the camera clock was set to
        public long? UtcSeconds;

        public string OffsetText
        {
            get
            {
                int s = OffsetSeconds;
                char sign = s < 0 ? '-' : '+';
                s = Math.Abs(s);
                return string.Format("{0}{1:00}:{2:00}", sign, s / 3600, (s % 3600) / 60);
            }
        }

        /// <summary>
        /// Capture instant in UTC down to the millisecond, as yyyyMMdd_HHmmssfff.
        /// UTC is the only axis shared by photos from different zones, so this is
        /// what a chronologically sortable file name has to lead with.
        /// Null when the file gave us no way to place it on that axis.
        /// The subsecond part comes from SubSecTimeOriginal, which Local already
        /// carries - zone offsets are whole minutes, so it is the same either way.
        /// </summary>
        public string UtcStamp
        {
            get
            {
                if (!UtcSeconds.HasValue) return null;
                var t = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Unspecified)
                    .AddSeconds(UtcSeconds.Value)
                    .AddMilliseconds(Local.Millisecond);
                return t.ToString("yyyyMMdd_HHmmssfff", CultureInfo.InvariantCulture);
            }
        }
    }

    public static class Resolver
    {
        static readonly DateTime Epoch = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Unspecified);

        static long ToUnix(DateTime naive) { return (long)(naive - Epoch).TotalSeconds; }
        static DateTime FromUnix(long s) { return Epoch.AddSeconds(s); }

        static DateTime? ParseExifDate(string s)
        {
            if (string.IsNullOrEmpty(s)) return null;
            s = s.Trim();
            string[] fmts = { "yyyy:MM:dd HH:mm:ss", "yyyy:MM:dd HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-ddTHH:mm:ss" };
            DateTime dt;
            if (DateTime.TryParseExact(s, fmts, CultureInfo.InvariantCulture, DateTimeStyles.None, out dt))
                return dt.Year > 1900 ? dt : (DateTime?)null;
            return null;
        }

        static int? ParseOffset(string s)
        {
            if (string.IsNullOrEmpty(s)) return null;
            s = s.Trim();
            if (s.Length < 6) return null;
            int sign = s[0] == '-' ? -1 : (s[0] == '+' ? 1 : 0);
            if (sign == 0) return null;
            int h, m;
            if (!int.TryParse(s.Substring(1, 2), out h)) return null;
            if (!int.TryParse(s.Substring(4, 2), out m)) return null;
            return sign * (h * 3600 + m * 60);
        }

        static int ParseSubSec(string s)
        {
            if (string.IsNullOrEmpty(s)) return 0;
            s = s.Trim();
            var sb = new StringBuilder();
            foreach (char c in s) if (char.IsDigit(c)) sb.Append(c);
            if (sb.Length == 0) return 0;
            string digits = (sb.ToString() + "000").Substring(0, 3);
            int ms;
            return int.TryParse(digits, out ms) ? ms : 0;
        }

        /// <summary>
        /// Re-expresses an already resolved capture instant in one fixed zone.
        /// Local wall-clock names are not chronologically sortable across a
        /// timezone boundary: driving from Greece (+03:00) to Albania (+02:00),
        /// a later photo gets an earlier name. Projecting every photo onto one
        /// reference zone keeps the ordering intact.
        /// Photos with no known UTC instant are left alone - there is nothing to
        /// convert from.
        /// </summary>
        public static void ApplyReferenceZone(Resolved r, TzDb db, int referenceZoneIndex)
        {
            if (r == null || !r.Ok || referenceZoneIndex < 0 || !r.UtcSeconds.HasValue) return;
            int off = db.OffsetForIndex(referenceZoneIndex, r.UtcSeconds.Value);
            int ms = r.Local.Millisecond;
            r.OffsetSeconds = off;
            r.Local = FromUnix(r.UtcSeconds.Value + off).AddMilliseconds(ms);
            r.Zone = db.ZoneNames[referenceZoneIndex];
        }

        /// <param name="mode">Auto | Gps | Exif | Local</param>
        /// <param name="referenceZoneIndex">Zone to express every time in, or -1 for the capture location.</param>
        public static Resolved Resolve(string path, TzDb db, string mode, int referenceZoneIndex)
        {
            var r = Resolve(path, db, mode);
            ApplyReferenceZone(r, db, referenceZoneIndex);
            return r;
        }

        /// <param name="mode">Auto | Gps | Exif | Local</param>
        public static Resolved Resolve(string path, TzDb db, string mode)
        {
            var r = new Resolved();
            RawTags t;
            try { t = MediaReader.Read(path); }
            catch (Exception ex) { r.Error = ex.Message; return r; }

            r.Kind = t.Kind;
            r.Make = t.Make;
            r.Model = t.Model;
            r.Lat = t.Lat;
            r.Lon = t.Lon;

            // 1. capture wall clock as the camera recorded it
            var dto = ParseExifDate(t.DateTimeOriginal) ?? ParseExifDate(t.DateTimeDigitized) ?? ParseExifDate(t.DateTime);
            int ms = ParseSubSec(t.SubSecTimeOriginal);
            if (dto.HasValue && ms > 0) dto = dto.Value.AddMilliseconds(ms);

            // 2. GPS instant in UTC (may be a slightly stale fix, so it is only
            //    used to derive the camera clock offset, never as the capture time)
            long? gpsUtc = null;
            if (!string.IsNullOrEmpty(t.GpsDateStamp) && t.GpsTimeStamp != null)
            {
                var parts = t.GpsDateStamp.Trim().Replace('-', ':').Split(':');
                int y, mo, dd;
                if (parts.Length == 3 && int.TryParse(parts[0], out y) && int.TryParse(parts[1], out mo)
                    && int.TryParse(parts[2], out dd) && y > 1900 && mo >= 1 && mo <= 12 && dd >= 1 && dd <= 31)
                {
                    try
                    {
                        var g = new DateTime(y, mo, dd, 0, 0, 0, DateTimeKind.Unspecified)
                            .AddHours(t.GpsTimeStamp[0]).AddMinutes(t.GpsTimeStamp[1]).AddSeconds(t.GpsTimeStamp[2]);
                        gpsUtc = ToUnix(g);
                    }
                    catch { }
                }
            }

            // 3. the camera clock's own UTC offset
            int? camOff = ParseOffset(t.OffsetTimeOriginal) ?? ParseOffset(t.OffsetTime) ?? ParseOffset(t.OffsetTimeDigitized);
            string camOffSrc = camOff.HasValue ? "OffsetTimeOriginal" : null;
            if (!camOff.HasValue && dto.HasValue && gpsUtc.HasValue)
            {
                long diff = ToUnix(dto.Value) - gpsUtc.Value;
                if (Math.Abs(diff) <= 15 * 3600)
                {
                    camOff = (int)(Math.Round(diff / 900.0) * 900);   // offsets are multiples of 15 min
                    camOffSrc = "DateTimeOriginal-GPS";
                }
            }
            r.CameraOffsetSeconds = camOff;

            // 4. the capture instant in UTC
            long? utc = null;
            string utcSrc = null;
            if (dto.HasValue && camOff.HasValue) { utc = ToUnix(dto.Value) - camOff.Value; utcSrc = camOffSrc; }
            else if (t.ContainerUtcSeconds.HasValue) { utc = t.ContainerUtcSeconds; utcSrc = "mvhd"; }
            else if (gpsUtc.HasValue && !dto.HasValue) { utc = gpsUtc; utcSrc = "GPSDateStamp"; }

            // 5. the zone the coordinates fall into
            int zi = -1;
            if (t.Lat.HasValue && t.Lon.HasValue && mode != "Local")
            {
                zi = db.FindZoneIndex(t.Lat.Value, t.Lon.Value);
                if (zi >= 0)
                {
                    r.Zone = db.ZoneNames[zi];
                    r.LocationZone = r.Zone;
                }
            }

            if (mode == "Gps" && zi < 0)
            {
                r.Error = Msg.Get(t.Lat.HasValue ? "err.noZone" : "err.noGps");
                return r;
            }

            // 6. put it together
            if (zi >= 0 && mode != "Exif")
            {
                long instant;
                if (utc.HasValue) instant = utc.Value;
                else if (dto.HasValue) { instant = db.UtcFromLocalIndex(zi, ToUnix(dto.Value)); r.Note = Join(r.Note, Msg.Get("note.assumedZone", r.Zone)); }
                else { r.Error = Msg.Get("err.noDate"); return r; }

                int off = db.OffsetForIndex(zi, instant);
                r.UtcSeconds = instant;
                r.OffsetSeconds = off;
                r.Local = FromUnix(instant + off);
                if (dto.HasValue && ms > 0) r.Local = r.Local.AddMilliseconds(ms - r.Local.Millisecond);
                r.TimeSource = utcSrc == null ? "GPS-zone" : "GPS-zone/" + utcSrc;
                if (camOff.HasValue && camOff.Value != off)
                    r.Note = Join(r.Note, Msg.Get("note.clockVsPlace", OffText(camOff.Value), OffText(off)));
                r.Ok = true;
                return r;
            }

            if (!dto.HasValue && t.ContainerUtcSeconds.HasValue)
            {
                r.Error = Msg.Get("err.videoNoGps");
                return r;
            }
            if (!dto.HasValue) { r.Error = Msg.Get("err.noDate"); return r; }

            if (camOff.HasValue)
            {
                r.Local = dto.Value;
                r.OffsetSeconds = camOff.Value;
                r.UtcSeconds = ToUnix(dto.Value) - camOff.Value;
                r.TimeSource = "ExifOffset";
                r.Note = Join(r.Note, Msg.Get(t.Lat.HasValue ? "err.noZone" : "note.usedOffset"));
                r.Ok = true;
                return r;
            }

            r.Local = dto.Value;
            r.OffsetSeconds = 0;
            r.TimeSource = "LocalAsIs";
            r.Note = Join(r.Note, Msg.Get("note.asRecorded"));
            r.Ok = true;
            return r;
        }

        static string OffText(int s)
        {
            char sign = s < 0 ? '-' : '+';
            s = Math.Abs(s);
            return string.Format("{0}{1:00}:{2:00}", sign, s / 3600, (s % 3600) / 60);
        }

        static string Join(string a, string b)
        {
            return string.IsNullOrEmpty(a) ? b : a + "; " + b;
        }
    }
}
