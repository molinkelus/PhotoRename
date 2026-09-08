using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Reflection;

// Generuje zdjecia z wycieczki Grecja -> Albania: kolejne ujecia co 20 minut
// realnego czasu, granica przekroczona w srodku. Wykorzystuje TestGen przez
// refleksje, zeby nie duplikowac zapisu EXIF-u.
class TripGen
{
    static void Main(string[] args)
    {
        string dir = args[0];
        string testGenExe = args[1];
        Directory.CreateDirectory(dir);
        foreach (var f in Directory.GetFiles(dir)) File.Delete(f);

        var asm = Assembly.LoadFrom(testGenExe);
        var tg = asm.GetType("TestGen");
        var specType = asm.GetType("TestGen+Spec", false) ?? asm.GetType("TestGen").GetNestedType("Spec", BindingFlags.NonPublic | BindingFlags.Public);
        var writeJpeg = tg.GetMethod("WriteJpeg", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);

        // Korfu, Grecja (+03:00) i Saranda, Albania (+02:00)
        double grLat = 39.6243, grLon = 19.9217;
        double alLat = 39.8756, alLon = 20.0053;

        // Telefon ma wlaczona automatyczna strefe, wiec jego zegar przeskakuje
        // razem z granica - dokladnie tak, jak to sie dzieje w rzeczywistosci.
        var startUtc = new DateTime(2026, 8, 19, 08, 00, 00, DateTimeKind.Utc);

        for (int i = 0; i < 12; i++)
        {
            var utc = startUtc.AddMinutes(20 * i);
            bool inGreece = i < 6;
            int offset = inGreece ? 3 : 2;
            double lat = inGreece ? grLat : alLat;
            double lon = inGreece ? grLon : alLon;
            var local = utc.AddHours(offset);

            var spec = Activator.CreateInstance(specType);
            Set(spec, "Name", "trip");
            Set(spec, "DateTimeOriginal", local.ToString("yyyy:MM:dd HH:mm:ss", CultureInfo.InvariantCulture));
            Set(spec, "OffsetTimeOriginal", string.Format("+{0:00}:00", offset));
            Set(spec, "Lat", (double?)lat);
            Set(spec, "Lon", (double?)lon);
            Set(spec, "GpsDateStamp", utc.ToString("yyyy:MM:dd", CultureInfo.InvariantCulture));
            Set(spec, "GpsTime", new double[] { utc.Hour, utc.Minute, utc.Second });

            // Nazwa wejsciowa taka, jaka nadaje Pixel: PXL_<lokalny czas>.jpg
            string name = string.Format("PXL_{0}_{1}.jpg",
                local.ToString("yyyyMMdd_HHmmss", CultureInfo.InvariantCulture),
                inGreece ? "GR" : "AL");
            writeJpeg.Invoke(null, new object[] { Path.Combine(dir, name), spec });

            Console.WriteLine("{0,-30} UTC {1}  lokalnie {2} {3}  ({4})",
                name, utc.ToString("HH:mm"), local.ToString("HH:mm"),
                string.Format("+{0:00}:00", offset), inGreece ? "Grecja" : "Albania");
        }
    }

    static void Set(object o, string field, object value)
    {
        var f = o.GetType().GetField(field, BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance);
        f.SetValue(o, value);
    }
}
