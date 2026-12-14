using System;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace LauncherWindows
{
    public static class CleanupFile
    {
        private const uint DeleteAccess = 0x00010000;
        private const uint ReadAttributes = 0x00000080;
        private const uint OpenExisting = 3;
        private const uint OpenReparsePoint = 0x00200000;
        private const uint UnsupportedAttributes = 0x00001411; // Offline, reparse point, directory, read-only.
        private const int FileBasicInfo = 0;
        private const int FileDispositionInfo = 4;
        private const int FileIdInfo = 18;
        private const uint ShareRead = 1;
        private const uint ShareAll = 7;
        private const int MaxPathLength = 32768;

        public sealed class Snapshot
        {
            public long Bytes { get; internal set; }
            public long Stamp { get; internal set; }
            public long Created { get; internal set; }
            internal FileId Identity { get; set; }
            internal long Changed { get; set; }
        }

        [StructLayout(LayoutKind.Sequential)]
        internal struct FileId
        {
            public ulong Volume, Low, High;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct BasicInfo
        {
            public long Created, Accessed, Written, Changed;
            public uint Attributes;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct FileIdentity
        {
            public uint Attributes;
            public uint CreationLow, CreationHigh;
            public uint AccessLow, AccessHigh;
            public uint WriteLow, WriteHigh;
            public uint Volume, LengthHigh, LengthLow, LinkCount, IndexHigh, IndexLow;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern SafeFileHandle CreateFile(string path, uint access, uint shareMode,
            IntPtr security, uint creation, uint flags, IntPtr template);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle handle, out FileIdentity info);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int kind,
            out FileId id, uint size);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int kind,
            out BasicInfo info, uint size);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern uint GetFinalPathNameByHandle(SafeFileHandle handle, StringBuilder path,
            uint capacity, uint flags);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool SetFileInformationByHandle(SafeFileHandle handle, int kind,
            ref byte value, uint size);

        private static long Join(uint high, uint low)
        {
            return ((long)high << 32) | low;
        }

        private static Snapshot ReadSnapshot(SafeFileHandle handle, string path)
        {
            if (handle.IsInvalid) return null;
            var resolved = new StringBuilder(512);
            var count = GetFinalPathNameByHandle(handle, resolved, (uint)resolved.Capacity, 0);
            if (count >= resolved.Capacity && count < MaxPathLength)
            {
                resolved = new StringBuilder((int)count + 1);
                count = GetFinalPathNameByHandle(handle, resolved, (uint)resolved.Capacity, 0);
            }
            if (count == 0 || count >= resolved.Capacity ||
                !string.Equals(resolved.ToString(), @"\\?\" + path, StringComparison.Ordinal))
                return null;

            FileIdentity file;
            FileId id;
            BasicInfo info;
            if (!GetFileInformationByHandle(handle, out file) ||
                (file.Attributes & UnsupportedAttributes) != 0 || file.LinkCount != 1 ||
                !GetFileInformationByHandleEx(handle, FileIdInfo, out id, (uint)Marshal.SizeOf(typeof(FileId))) ||
                !GetFileInformationByHandleEx(handle, FileBasicInfo, out info, (uint)Marshal.SizeOf(typeof(BasicInfo))))
                return null;

            return new Snapshot
            {
                Bytes = Join(file.LengthHigh, file.LengthLow),
                Stamp = info.Written,
                Created = info.Created,
                Changed = info.Changed,
                Identity = id
            };
        }

        public static Snapshot Inspect(string path)
        {
            using (var handle = CreateFile(path, ReadAttributes, ShareAll,
                IntPtr.Zero, OpenExisting, OpenReparsePoint, IntPtr.Zero))
                return ReadSnapshot(handle, path);
        }

        public static bool DeleteIfUnchanged(string path, Snapshot expected)
        {
            if (expected == null) return false;

            // Keep this exact handle open without sharing writes, renames or deletion.
            using (var handle = CreateFile(path, DeleteAccess | ReadAttributes, ShareRead,
                IntPtr.Zero, OpenExisting, OpenReparsePoint, IntPtr.Zero))
            {
                var actual = ReadSnapshot(handle, path);
                if (actual == null || actual.Bytes != expected.Bytes || actual.Stamp != expected.Stamp ||
                    actual.Created != expected.Created || actual.Changed != expected.Changed ||
                    actual.Identity.Volume != expected.Identity.Volume ||
                    actual.Identity.Low != expected.Identity.Low || actual.Identity.High != expected.Identity.High)
                    return false;

                byte deleteOnClose = 1;
                return SetFileInformationByHandle(handle, FileDispositionInfo, ref deleteOnClose, 1);
            }
        }
    }
}

