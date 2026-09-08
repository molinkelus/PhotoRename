using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Text;

// Generates synthetic test media with controlled EXIF, so Rename-Photos.ps1 can
// be validated without touching real photos.
class TestGen
{
    class Ent
    {
        public ushort Tag, Type;
        public uint Count;
        public byte[] Val;      // already encoded, little endian
        public Ent(ushort tag, ushort type, uint count, byte[] val) { Tag = tag; Type = type; Count = count; Val = val; }
    }

    static byte[] Ascii(string s)
    {
        var b = Encoding.ASCII.GetBytes(s);
        var r = new byte[b.Length + 1];
        Array.Copy(b, r, b.Length);
        return r;
    }

    static byte[] U32(uint v) { return BitConverter.GetBytes(v); }

    static byte[] Rats(params double[] vals)
    {
        var ms = new MemoryStream();
        foreach (var v in vals)
        {
            uint den = 1000;
            uint num = (uint)Math.Round(v * den);
            ms.Write(U32(num), 0, 4);
            ms.Write(U32(den), 0, 4);
        }
        return ms.ToArray();
    }

    // Builds one IFD (entries + its external data area) placed at ifdOff inside the TIFF block.
    static byte[] BuildIfd(List<Ent> entries, int ifdOff, uint nextIfd)
    {
        entries.Sort((a, b) => a.Tag.CompareTo(b.Tag));
        int nEnt = entries.Count;
        int dirSize = 2 + 12 * nEnt + 4;
        var dir = new MemoryStream();
        var data = new MemoryStream();
        dir.Write(BitConverter.GetBytes((ushort)nEnt), 0, 2);
        foreach (var e in entries)
        {
            dir.Write(BitConverter.GetBytes(e.Tag), 0, 2);
            dir.Write(BitConverter.GetBytes(e.Type), 0, 2);
            dir.Write(U32(e.Count), 0, 4);
            if (e.Val.Length <= 4)
            {
                var pad = new byte[4];
                Array.Copy(e.Val, pad, e.Val.Length);
                dir.Write(pad, 0, 4);
            }
            else
            {
                dir.Write(U32((uint)(ifdOff + dirSize + data.Length)), 0, 4);
                data.Write(e.Val, 0, e.Val.Length);
                if (data.Length % 2 == 1) data.WriteByte(0);
            }
        }
        dir.Write(U32(nextIfd), 0, 4);
        var all = new MemoryStream();
        var d1 = dir.ToArray();
        var d2 = data.ToArray();
        all.Write(d1, 0, d1.Length);
        all.Write(d2, 0, d2.Length);
        return all.ToArray();
    }

    class Spec
    {
        public string Name;
        public string DateTimeOriginal;   // "yyyy:MM:dd HH:mm:ss"
        public string SubSec;
        public string OffsetTimeOriginal; // "+02:00" or null
        public double? Lat, Lon;
        public string GpsDateStamp;       // "yyyy:MM:dd" or null
        public double[] GpsTime;          // h, m, s
        public string Expect;             // what the tool should produce, for the checklist
    }

    static byte[] BuildExif(Spec s)
    {
        // pass 1: sizes with placeholder pointers, pass 2: real offsets
        uint exifPtr = 0, gpsPtr = 0;
        byte[] ifd0 = null, exifIfd = null, gpsIfd = null;

        for (int pass = 0; pass < 2; pass++)
        {
            var e0 = new List<Ent>();
            e0.Add(new Ent(0x010F, 2, 7, Ascii("Google")));
            e0.Add(new Ent(0x0110, 2, 13, Ascii("Pixel 10 Pro")));
            if (s.DateTimeOriginal != null) e0.Add(new Ent(0x0132, 2, 20, Ascii(s.DateTimeOriginal)));
            e0.Add(new Ent(0x8769, 4, 1, U32(exifPtr)));
            if (s.Lat.HasValue) e0.Add(new Ent(0x8825, 4, 1, U32(gpsPtr)));

            var ee = new List<Ent>();
            if (s.DateTimeOriginal != null) ee.Add(new Ent(0x9003, 2, 20, Ascii(s.DateTimeOriginal)));
            if (s.SubSec != null) ee.Add(new Ent(0x9291, 2, (uint)s.SubSec.Length + 1, Ascii(s.SubSec)));
            if (s.OffsetTimeOriginal != null) ee.Add(new Ent(0x9011, 2, 7, Ascii(s.OffsetTimeOriginal)));

            var eg = new List<Ent>();
            if (s.Lat.HasValue)
            {
                double la = Math.Abs(s.Lat.Value), lo = Math.Abs(s.Lon.Value);
                eg.Add(new Ent(0x0000, 1, 4, new byte[] { 2, 3, 0, 0 }));
                eg.Add(new Ent(0x0001, 2, 2, Ascii(s.Lat.Value >= 0 ? "N" : "S")));
                eg.Add(new Ent(0x0002, 5, 3, Rats(Math.Floor(la), Math.Floor((la - Math.Floor(la)) * 60), ((la - Math.Floor(la)) * 60 - Math.Floor((la - Math.Floor(la)) * 60)) * 60)));
                eg.Add(new Ent(0x0003, 2, 2, Ascii(s.Lon.Value >= 0 ? "E" : "W")));
                eg.Add(new Ent(0x0004, 5, 3, Rats(Math.Floor(lo), Math.Floor((lo - Math.Floor(lo)) * 60), ((lo - Math.Floor(lo)) * 60 - Math.Floor((lo - Math.Floor(lo)) * 60)) * 60)));
                if (s.GpsTime != null) eg.Add(new Ent(0x0007, 5, 3, Rats(s.GpsTime[0], s.GpsTime[1], s.GpsTime[2])));
                if (s.GpsDateStamp != null) eg.Add(new Ent(0x001D, 2, 11, Ascii(s.GpsDateStamp)));
            }

            ifd0 = BuildIfd(e0, 8, 0);
            exifPtr = (uint)(8 + ifd0.Length);
            exifIfd = BuildIfd(ee, (int)exifPtr, 0);
            gpsPtr = (uint)(exifPtr + exifIfd.Length);
            gpsIfd = eg.Count > 0 ? BuildIfd(eg, (int)gpsPtr, 0) : new byte[0];
        }

        var tiff = new MemoryStream();
        tiff.Write(new byte[] { 0x49, 0x49, 0x2A, 0x00 }, 0, 4);
        tiff.Write(U32(8), 0, 4);
        tiff.Write(ifd0, 0, ifd0.Length);
        tiff.Write(exifIfd, 0, exifIfd.Length);
        tiff.Write(gpsIfd, 0, gpsIfd.Length);
        return tiff.ToArray();
    }

    static byte[] TinyJpeg()
    {
        using (var bmp = new Bitmap(8, 8))
        using (var g = Graphics.FromImage(bmp))
        using (var ms = new MemoryStream())
        {
            g.Clear(Color.SteelBlue);
            bmp.Save(ms, ImageFormat.Jpeg);
            return ms.ToArray();
        }
    }

    static void WriteJpeg(string path, Spec s)
    {
        var body = TinyJpeg();
        var tiff = BuildExif(s);
        var app1 = new MemoryStream();
        app1.Write(Encoding.ASCII.GetBytes("Exif"), 0, 4);
        app1.WriteByte(0);
        app1.WriteByte(0);
        app1.Write(tiff, 0, tiff.Length);
        var payload = app1.ToArray();

        using (var fs = File.Create(path))
        {
            fs.WriteByte(0xFF); fs.WriteByte(0xD8);                       // SOI
            fs.WriteByte(0xFF); fs.WriteByte(0xE1);                       // APP1
            int len = payload.Length + 2;
            fs.WriteByte((byte)(len >> 8)); fs.WriteByte((byte)(len & 0xFF));
            fs.Write(payload, 0, payload.Length);
            fs.Write(body, 2, body.Length - 2);                           // rest of the JPEG, past its own SOI
        }
    }

    // ---- minimal HEIF holding one Exif item ----

    static void WriteBoxRaw(Stream s, byte[] type4, byte[] payload)
    {
        int size = 8 + payload.Length;
        s.WriteByte((byte)(size >> 24)); s.WriteByte((byte)(size >> 16));
        s.WriteByte((byte)(size >> 8)); s.WriteByte((byte)size);
        s.Write(type4, 0, 4);
        s.Write(payload, 0, payload.Length);
    }

    static void WriteBox(Stream s, string type, byte[] payload)
    {
        WriteBoxRaw(s, Encoding.ASCII.GetBytes(type), payload);
    }

    static byte[] BE32(uint v) { return new byte[] { (byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v }; }
    static byte[] BE16(ushort v) { return new byte[] { (byte)(v >> 8), (byte)v }; }

    static byte[] BuildHeifFile(byte[] itemBytes, byte[] iinf, uint mdatOff)
    {
        // iloc version 1: offset_size=4, length_size=4, base_offset_size=0, index_size=0
        var iloc = new MemoryStream();
        iloc.WriteByte(1); iloc.Write(new byte[3], 0, 3);
        iloc.WriteByte(0x44);                      // offset_size=4, length_size=4
        iloc.WriteByte(0x00);                      // base_offset_size=0, index_size=0
        iloc.Write(BE16(1), 0, 2);                 // item_count
        iloc.Write(BE16(1), 0, 2);                 // item_ID
        iloc.Write(BE16(0), 0, 2);                 // construction_method
        iloc.Write(BE16(0), 0, 2);                 // data_reference_index
        iloc.Write(BE16(1), 0, 2);                 // extent_count
        iloc.Write(BE32(mdatOff), 0, 4);           // extent_offset
        iloc.Write(BE32((uint)itemBytes.Length), 0, 4);

        var hdlr = new MemoryStream();
        hdlr.WriteByte(0); hdlr.Write(new byte[3], 0, 3);
        hdlr.Write(BE32(0), 0, 4);
        hdlr.Write(Encoding.ASCII.GetBytes("pict"), 0, 4);
        hdlr.Write(new byte[12], 0, 12);
        hdlr.WriteByte(0);

        var metaPayload = new MemoryStream();
        metaPayload.WriteByte(0); metaPayload.Write(new byte[3], 0, 3);   // FullBox
        WriteBox(metaPayload, "hdlr", hdlr.ToArray());
        WriteBox(metaPayload, "iinf", iinf);
        WriteBox(metaPayload, "iloc", iloc.ToArray());

        var file = new MemoryStream();
        var ftyp = new MemoryStream();
        ftyp.Write(Encoding.ASCII.GetBytes("heic"), 0, 4);
        ftyp.Write(BE32(0), 0, 4);
        ftyp.Write(Encoding.ASCII.GetBytes("mif1"), 0, 4);
        WriteBox(file, "ftyp", ftyp.ToArray());
        WriteBox(file, "meta", metaPayload.ToArray());
        WriteBox(file, "mdat", itemBytes);
        return file.ToArray();
    }

    static void WriteHeif(string path, Spec s)
    {
        var tiff = BuildExif(s);
        var exifItem = new MemoryStream();
        exifItem.Write(BE32(0), 0, 4);                 // exif_tiff_header_offset
        exifItem.Write(tiff, 0, tiff.Length);
        var itemBytes = exifItem.ToArray();

        // infe (version 2): item_ID=1, protection=0, item_type='Exif'
        var infe = new MemoryStream();
        infe.WriteByte(2); infe.Write(new byte[3], 0, 3);
        infe.Write(BE16(1), 0, 2);
        infe.Write(BE16(0), 0, 2);
        infe.Write(Encoding.ASCII.GetBytes("Exif"), 0, 4);
        infe.WriteByte(0);
        var infeBox = new MemoryStream();
        WriteBox(infeBox, "infe", infe.ToArray());

        var iinf = new MemoryStream();
        iinf.WriteByte(0); iinf.Write(new byte[3], 0, 3);
        iinf.Write(BE16(1), 0, 2);                     // entry_count
        var ib = infeBox.ToArray();
        iinf.Write(ib, 0, ib.Length);
        var iinfBytes = iinf.ToArray();

        // The extent offset is absolute, so the layout has to be measured first.
        var first = BuildHeifFile(itemBytes, iinfBytes, 0);
        uint mdatPayloadOffset = (uint)(first.Length - itemBytes.Length);
        File.WriteAllBytes(path, BuildHeifFile(itemBytes, iinfBytes, mdatPayloadOffset));
    }

    // ---- minimal MP4 ----

    static void WriteMp4(string path, DateTime utc, double? lat, double? lon)
    {
        var mvhd = new MemoryStream();
        mvhd.WriteByte(0); mvhd.Write(new byte[3], 0, 3);
        uint created = (uint)(utc - new DateTime(1904, 1, 1)).TotalSeconds;
        mvhd.Write(BE32(created), 0, 4);
        mvhd.Write(BE32(created), 0, 4);
        mvhd.Write(BE32(1000), 0, 4);
        mvhd.Write(BE32(5000), 0, 4);
        mvhd.Write(new byte[80], 0, 80);

        var moovPayload = new MemoryStream();
        WriteBox(moovPayload, "mvhd", mvhd.ToArray());
        if (lat.HasValue)
        {
            string iso = string.Format(System.Globalization.CultureInfo.InvariantCulture, "{0}{1:00.0000}{2}{3:000.0000}/",
                lat.Value >= 0 ? "+" : "-", Math.Abs(lat.Value), lon.Value >= 0 ? "+" : "-", Math.Abs(lon.Value));
            var xyz = new MemoryStream();
            var sb = Encoding.ASCII.GetBytes(iso);
            xyz.Write(BE16((ushort)sb.Length), 0, 2);
            xyz.Write(BE16(0x15C7), 0, 2);
            xyz.Write(sb, 0, sb.Length);
            var udta = new MemoryStream();
            WriteBoxRaw(udta, new byte[] { 0xA9, (byte)'x', (byte)'y', (byte)'z' }, xyz.ToArray());
            WriteBox(moovPayload, "udta", udta.ToArray());
        }

        using (var fs = File.Create(path))
        {
            var ftyp = new MemoryStream();
            ftyp.Write(Encoding.ASCII.GetBytes("isom"), 0, 4);
            ftyp.Write(BE32(512), 0, 4);
            ftyp.Write(Encoding.ASCII.GetBytes("mp41"), 0, 4);
            WriteBox(fs, "ftyp", ftyp.ToArray());
            WriteBox(fs, "moov", moovPayload.ToArray());
            WriteBox(fs, "mdat", new byte[16]);
        }
    }

    static void Main(string[] args)
    {
        string dir = args[0];
        Directory.CreateDirectory(dir);
        foreach (var f in Directory.GetFiles(dir)) File.Delete(f);

        var specs = new List<Spec>();

        // Warszawa, zima: zegar +01:00, strefa Europe/Warsaw
        specs.Add(new Spec { Name = "01-warszawa-zima", DateTimeOriginal = "2026:01:15 14:32:05", OffsetTimeOriginal = "+01:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:01:15", GpsTime = new double[] { 13, 32, 5 },
            Expect = "20260115_143205 (Europe/Warsaw +01:00)" });

        // Warszawa, lato (DST)
        specs.Add(new Spec { Name = "02-warszawa-lato", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "20260715_143205 (Europe/Warsaw +02:00)" });

        // Tokio, ale zegar telefonu wciaz warszawski (+02:00) -> nazwa ma byc tokijska
        specs.Add(new Spec { Name = "03-tokio-zegar-warszawski", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 35.6762, Lon = 139.6503, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "20260715_213205 (Asia/Tokyo +09:00)" });

        // brak tagu offsetu - offset wyliczony z roznicy DateTimeOriginal vs GPS UTC
        specs.Add(new Spec { Name = "04-bez-tagu-offsetu", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = null,
            Lat = 35.6762, Lon = 139.6503, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "20260715_213205 (Asia/Tokyo +09:00)" });

        // brak GPS, jest offset
        specs.Add(new Spec { Name = "05-bez-gps-jest-offset", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Expect = "20260715_143205 (ExifOffset)" });

        // brak GPS i brak offsetu
        specs.Add(new Spec { Name = "06-tylko-datetimeoriginal", DateTimeOriginal = "2026:07:15 14:32:05",
            Expect = "20260715_143205 (LocalAsIs)" });

        // GPS bez GPSDateStamp, ale z tagiem offsetu
        specs.Add(new Spec { Name = "07-gps-bez-datestamp", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122,
            Expect = "20260715_143205 (Europe/Warsaw +02:00)" });

        // polkula poludniowa, DST w styczniu
        specs.Add(new Spec { Name = "08-sydney-styczen", DateTimeOriginal = "2026:01:15 14:32:05", OffsetTimeOriginal = "+11:00",
            Lat = -33.8688, Lon = 151.2093, GpsDateStamp = "2026:01:15", GpsTime = new double[] { 3, 32, 5 },
            Expect = "20260115_143205 (Australia/Sydney +11:00)" });

        // strefa z 45-minutowym przesunieciem
        specs.Add(new Spec { Name = "09-katmandu", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 27.7172, Lon = 85.3240, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "20260715_181705 (Asia/Kathmandu +05:45)" });

        // UTC+14
        specs.Add(new Spec { Name = "10-kiritimati", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 1.8721, Lon = -157.4278, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "20260716_023205 (Pacific/Kiritimati +14:00)" });

        // kolizja: dwa zdjecia z tej samej sekundy
        specs.Add(new Spec { Name = "11-kolizja-a", DateTimeOriginal = "2026:05:01 08:00:00", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:05:01", GpsTime = new double[] { 6, 0, 0 },
            Expect = "20260501_080000" });
        specs.Add(new Spec { Name = "12-kolizja-b", DateTimeOriginal = "2026:05:01 08:00:00", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:05:01", GpsTime = new double[] { 6, 0, 0 },
            Expect = "20260501_080000_1" });

        // subsekundy
        specs.Add(new Spec { Name = "13-subsekundy", DateTimeOriginal = "2026:05:01 09:00:00", SubSec = "456", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:05:01", GpsTime = new double[] { 7, 0, 0 },
            Expect = "20260501_090000 (subsec 456 dostepne przez -Format)" });

        // GPS na morzu -> strefa Etc/GMT
        specs.Add(new Spec { Name = "14-atlantyk", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 40.0, Lon = -30.0, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "Etc/GMT+2 -> 20260715_103205" });

        // zdjecie tuz przed zmiana czasu w Polsce (2026-10-25 03:00 -> 02:00)
        specs.Add(new Spec { Name = "15-przed-zmiana-czasu", DateTimeOriginal = "2026:10:25 02:59:00", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:10:25", GpsTime = new double[] { 0, 59, 0 },
            Expect = "20261025_025900 (+02:00, jeszcze czas letni)" });

        // to samo pol godziny pozniej w UTC -> juz czas zimowy
        specs.Add(new Spec { Name = "16-po-zmianie-czasu", DateTimeOriginal = "2026:10:25 03:29:00", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:10:25", GpsTime = new double[] { 1, 29, 0 },
            Expect = "20261025_022900 (+01:00, juz czas zimowy)" });

        // Para z GODZINY WYSTEPUJACEJ DWA RAZY. Przy cofnieciu zegara 02:30 jest
        // najpierw przy +02:00, a godzine pozniej znow przy +01:00. Oba zdjecia
        // maja identyczny czas lokalny, wiec rozstrzygniecie kolizji musi isc po
        // UTC - inaczej sufiks _1 trafia losowo i kolejnosc sie odwraca.
        specs.Add(new Spec { Name = "21-dwuznaczna-godzina-pierwsza", DateTimeOriginal = "2026:10:25 02:30:00", OffsetTimeOriginal = "+02:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:10:25", GpsTime = new double[] { 0, 30, 0 },
            Expect = "UTC 00:30, lokalnie 02:30 +02:00 - musi dostac nazwe BEZ sufiksu" });
        specs.Add(new Spec { Name = "22-dwuznaczna-godzina-druga", DateTimeOriginal = "2026:10:25 02:30:00", OffsetTimeOriginal = "+01:00",
            Lat = 52.2297, Lon = 21.0122, GpsDateStamp = "2026:10:25", GpsTime = new double[] { 1, 30, 0 },
            Expect = "UTC 01:30, lokalnie 02:30 +01:00 - musi dostac sufiks _1" });

        // Strefa niepelnogodzinna do sprawdzenia znacznika %z (Katmandu +05:45).
        // PowerShell przy [int](20700/3600) zaokragla do 6 i dawalo +0645.
        specs.Add(new Spec { Name = "23-polgodzinna-strefa-indie", DateTimeOriginal = "2026:07:15 14:32:05", OffsetTimeOriginal = "+02:00",
            Lat = 28.6139, Lon = 77.2090, GpsDateStamp = "2026:07:15", GpsTime = new double[] { 12, 32, 5 },
            Expect = "Asia/Kolkata +05:30 -> %z musi dac +0530" });

        foreach (var s in specs)
        {
            WriteJpeg(Path.Combine(dir, "IMG_" + s.Name + ".jpg"), s);
        }

        // HEIC z tym samym EXIF-em jak przypadek 02
        WriteHeif(Path.Combine(dir, "IMG_17-heic-warszawa.heic"), specs[1]);

        // grupa: .dng bez EXIF-u + .jpg z EXIF-em, ta sama nazwa bazowa
        WriteJpeg(Path.Combine(dir, "IMG_18-para.jpg"), specs[0]);
        File.WriteAllBytes(Path.Combine(dir, "IMG_18-para.dng"), new byte[] { 0x49, 0x49, 0x2A, 0x00, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 });

        // MP4: 2026-07-15 12:32:05 UTC w Tokio -> 21:32:05
        WriteMp4(Path.Combine(dir, "VID_19-tokio.mp4"), new DateTime(2026, 7, 15, 12, 32, 5), 35.6762, 139.6503);
        // MP4 bez GPS
        WriteMp4(Path.Combine(dir, "VID_20-bez-gps.mp4"), new DateTime(2026, 7, 15, 12, 32, 5), null, null);

        Console.WriteLine("Wygenerowano pliki w " + dir);
        foreach (var s in specs) Console.WriteLine("  IMG_" + s.Name + ".jpg  =>  " + s.Expect);
        Console.WriteLine("  IMG_17-heic-warszawa.heic  =>  jak 02");
        Console.WriteLine("  IMG_18-para.jpg/.dng       =>  obie na 20260115_143205");
        Console.WriteLine("  VID_19-tokio.mp4           =>  20260715_213205 (Asia/Tokyo)");
        Console.WriteLine("  VID_20-bez-gps.mp4         =>  pominiete (brak GPS)");
    }
}
