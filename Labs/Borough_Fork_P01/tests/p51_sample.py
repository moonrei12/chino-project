import ctypes as ct
from ctypes import wintypes as wt
import time, sys, csv
from pathlib import Path

# Read only the primary thread of the benchmark process started by the launcher.
api=ct.WinDLL("kernel32", use_last_error=True)
api.OpenThread.argtypes=[wt.DWORD,wt.BOOL,wt.DWORD]
api.OpenThread.restype=wt.HANDLE
api.GetProcessIdOfThread.argtypes=[wt.HANDLE]
api.QueryThreadCycleTime.argtypes=[wt.HANDLE,ct.POINTER(ct.c_ulonglong)]
api.CloseHandle.argtypes=[wt.HANDLE]
tick=ct.c_ulonglong()
tid=int(sys.argv[2])
handle=api.OpenThread(0x0800,False,tid)
if not handle or api.GetProcessIdOfThread(handle)!=int(sys.argv[1]):
    raise RuntimeError("Unexpected benchmark thread")
api.CreateWaitableTimerExW.restype=wt.HANDLE
api.SetWaitableTimer.argtypes=[wt.HANDLE,ct.POINTER(ct.c_longlong),wt.LONG,wt.LPVOID,wt.LPVOID,wt.BOOL]
api.WaitForSingleObject.argtypes=[wt.HANDLE,wt.DWORD]
timer=api.CreateWaitableTimerExW(None,None,2,0x1f0003)
delay=ct.c_longlong(-9000)
samples=[]
try:
    start=time.monotonic()
    last=0
    alive=start
    while time.monotonic()-start<90:
        if not api.QueryThreadCycleTime(handle,ct.byref(tick)):break
        samples.append((time.time_ns()//1000,tick.value))
        if tick.value!=last:
            last=tick.value
            alive=time.monotonic()
        elif time.monotonic()-alive>3:break
        if timer and api.SetWaitableTimer(timer,ct.byref(delay),0,None,None,False):
            api.WaitForSingleObject(timer,50)
        else:
            time.sleep(.001)
finally:
    api.CloseHandle(handle)
    if timer:api.CloseHandle(timer)
with (Path(__file__).resolve().parents[1]/"_qa/p51_thread.csv").open("w",newline="") as f:
    csv.writer(f).writerows(samples)
print("THREAD",tid,len(samples))