import os, strutils, osproc, strformat
when defined(windows):
  import winim/lean

proc isAllDigits(s: string): bool =
  for c in s:
    if not c.isDigit:
      return false
  true

proc getHostname(): string =
  when defined(linux):
    if fileExists("/etc/hostname"):
      readFile("/etc/hostname").strip()
    else:
      execProcess("uname -n").strip()
  elif defined(windows):
    let compName = getEnv("COMPUTERNAME")
    if compName.len > 0: compName else: "UnknownHost"
  else:
    "UnknownHost"

proc getUptime(): string =
  when defined(linux):
    let uptimeStr = readFile("/proc/uptime").split(' ')[0]
    let uptimeSec = parseFloat(uptimeStr).int
    fmt"{uptimeSec div 3600}h {(uptimeSec mod 3600) div 60}m"
  elif defined(windows):
    let ms = GetTickCount64()
    let uptimeSec = int(ms div 1000)
    fmt"{uptimeSec div 3600}h {(uptimeSec mod 3600) div 60}m"
  else:
    "N/A"

when defined(windows):
  proc getRegistryString(hKey: HKEY; subKey, valueName: string): string =
    var hSubKey: HKEY
    if RegOpenKeyEx(hKey, cstring(subKey), 0, KEY_READ, addr hSubKey) != ERROR_SUCCESS:
      return ""
    defer: RegCloseKey(hSubKey)

    var buf: array[512, WCHAR] # WCHAR is UTF-16
    var bufSize: DWORD = DWORD(sizeof(buf))
    var typ: DWORD
    if RegQueryValueEx(hSubKey, cstring(valueName), nil, addr typ,
                       cast[LPBYTE](addr buf[0]), addr bufSize) != ERROR_SUCCESS:
      return ""
    if typ != REG_SZ and typ != REG_EXPAND_SZ:
      return ""
    let wcharCount = int(bufSize div 2)
    if wcharCount <= 1:
      return ""
    $cast[WideCString](unsafeAddr buf[0])

  proc getCPU(): string =
    const regPath = r"Hardware\Description\System\CentralProcessor\0"
    let cpuName = getRegistryString(HKEY_LOCAL_MACHINE, regPath, "ProcessorNameString")
    if cpuName.len > 0: cpuName else: "Unknown CPU"
else:
  proc getCPU(): string =
    when defined(linux):
      for line in lines("/proc/cpuinfo"):
        let lc = line.strip()
        if lc.toLowerAscii().startsWith("model name"):
          let parts = lc.split(":", 2)
          if parts.len == 2:
            return parts[1].strip()
      let arch = execProcess("uname -m").strip()
      if arch.len > 0: arch else: "Unknown CPU"
    else:
      "Unknown CPU"

proc getMemory(): string =
  when defined(linux):
    var totalMemKB, freeMemKB: int
    for line in lines("/proc/meminfo"):
      let lc = line.strip()
      if lc.toLowerAscii().startsWith("memtotal:"):
        totalMemKB = parseInt(lc.splitWhitespace()[1])
      elif lc.toLowerAscii().startsWith("memavailable:"):
        freeMemKB = parseInt(lc.splitWhitespace()[1])
      if totalMemKB > 0 and freeMemKB > 0:
        break
    fmt"{float(totalMemKB) / (1024*1024):.2f} GiB total, {float(freeMemKB) / (1024*1024):.2f} GiB free"
  elif defined(windows):
    let output = execProcess("systeminfo")
    var memStr = ""
    for line in output.splitLines():
      if line.contains("Total Physical Memory"):
        memStr = line.split(':')[1].strip().replace(",", "")
        break
    if memStr.len > 0 and isAllDigits(memStr.split(' ')[0]):
      let memGiB = float(parseInt(memStr.split(' ')[0])) / 1024.0
      fmt"{memGiB:.2f} GiB total"
    else:
      "Unknown Mem"
  else:
    "Unknown Mem"

proc getShell(): string =
  when defined(linux):
    let shell = getEnv("SHELL")
    if shell.len > 0: shell else: "Unknown"
  elif defined(windows):
    let comspec = getEnv("COMSPEC")
    if comspec.len > 0: comspec else: "cmd.exe"
  else:
    "Unknown"

proc getLinuxDistro(): string =
  if fileExists("/etc/os-release"):
    for line in lines("/etc/os-release"):
      if line.startsWith("PRETTY_NAME="):
        var val = line.split('=', 2)[1].strip()
        if val.startsWith("\"") and val.endsWith("\""):
          val = val[1..^2]
        return val
  "Unknown Linux Distro"

proc getWindowsOSInfo(): string =
  let output = execProcess("systeminfo")
  var osName, osVersion: string
  for line in output.splitLines():
    if line.startsWith("OS Name"):
      osName = line.split(':', 2)[1].strip()
    elif line.startsWith("OS Version"):
      osVersion = line.split(':', 2)[1].strip()
    if osName.len > 0 and osVersion.len > 0:
      break
  if osName.len > 0 and osVersion.len > 0:
    fmt"{osName} ({osVersion})"
  elif osName.len > 0:
    osName
  else:
    "Unknown Windows Version"

proc printOSInfo() =
  when defined(linux):
    echo "Linux Distro: ", getLinuxDistro()
  elif defined(windows):
    echo "Windows Version: ", getWindowsOSInfo()
  else:
    echo "OS info not available"

proc main() =
  printOSInfo()
  echo fmt"""
Hostname: {getHostname()}
CPU:      {getCPU()}
Memory:   {getMemory()}
Uptime:   {getUptime()}
Shell:    {getShell()}
"""

when isMainModule:
  main()
