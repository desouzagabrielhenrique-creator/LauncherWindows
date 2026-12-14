using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

namespace LauncherWindows
{
    public static class PowerTimers
    {
        [DllImport("powrprof.dll")]
        private static extern uint PowerReadACValueIndex(IntPtr root, ref Guid scheme, ref Guid subgroup, ref Guid setting, out uint value);

        [DllImport("powrprof.dll")]
        private static extern uint PowerReadDCValueIndex(IntPtr root, ref Guid scheme, ref Guid subgroup, ref Guid setting, out uint value);

        public static uint Read(Guid scheme, Guid subgroup, Guid setting, bool onBattery)
        {
            uint value;
            var error = onBattery
                ? PowerReadDCValueIndex(IntPtr.Zero, ref scheme, ref subgroup, ref setting, out value)
                : PowerReadACValueIndex(IntPtr.Zero, ref scheme, ref subgroup, ref setting, out value);
            if (error != 0) throw new Win32Exception((int)error);
            return value;
        }
    }
}

