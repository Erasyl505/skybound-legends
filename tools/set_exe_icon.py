# Заменить иконку в Windows exe (ресурсы RT_GROUP_ICON / RT_ICON) через WinAPI UpdateResource.
# Запуск: python tools/set_exe_icon.py <game.exe> <icon.ico>
import ctypes
import struct
import sys
from ctypes import wintypes

k32 = ctypes.WinDLL("kernel32", use_last_error=True)
k32.BeginUpdateResourceW.restype = wintypes.HANDLE
k32.BeginUpdateResourceW.argtypes = [wintypes.LPCWSTR, wintypes.BOOL]
k32.UpdateResourceW.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, wintypes.WORD, ctypes.c_void_p, wintypes.DWORD]
k32.EndUpdateResourceW.argtypes = [wintypes.HANDLE, wintypes.BOOL]
k32.LoadLibraryExW.restype = wintypes.HMODULE
k32.LoadLibraryExW.argtypes = [wintypes.LPCWSTR, wintypes.HANDLE, wintypes.DWORD]
k32.FreeLibrary.argtypes = [wintypes.HMODULE]
ENUMPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HMODULE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p)
k32.EnumResourceNamesW.argtypes = [wintypes.HMODULE, ctypes.c_void_p, ENUMPROC, ctypes.c_void_p]
k32.EnumResourceLanguagesW.argtypes = [wintypes.HMODULE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
RT_ICON, RT_GROUP_ICON = 3, 14
LANGPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HMODULE, ctypes.c_void_p, ctypes.c_void_p, wintypes.WORD, ctypes.c_void_p)


def existing(exe):
    h = k32.LoadLibraryExW(exe, None, 0x2)  # LOAD_LIBRARY_AS_DATAFILE
    found = {RT_ICON: [], RT_GROUP_ICON: []}
    for rt in (RT_ICON, RT_GROUP_ICON):
        def cb(hm, t, name, lp, rt=rt):
            langs = []
            def lcb(hm2, t2, n2, lang, lp2):
                langs.append(lang)
                return True
            lproc = LANGPROC(lcb)
            k32.EnumResourceLanguagesW(hm, t, name, ctypes.cast(lproc, ctypes.c_void_p), None)
            found[rt].append((name if name and name < 0x10000 else ctypes.wstring_at(name), langs))
            return True
        k32.EnumResourceNamesW(h, rt, ENUMPROC(cb), None)
    k32.FreeLibrary(h)
    return found


def main(exe, ico):
    old = existing(exe)
    data = open(ico, "rb").read()
    _, _, count = struct.unpack_from("<HHH", data, 0)
    entries = []
    for i in range(count):
        w, h, cc, res, planes, bpp, size, off = struct.unpack_from("<BBBBHHII", data, 6 + i * 16)
        entries.append((w, h, cc, res, planes, bpp, size, data[off:off + size]))
    hu = k32.BeginUpdateResourceW(exe, False)
    if not hu:
        raise SystemExit("BeginUpdateResource failed %d" % ctypes.get_last_error())
    # удалить старые иконки (все языки), чтобы не осталось лишних размеров
    for name, langs in old[RT_ICON]:
        for lang in langs:
            k32.UpdateResourceW(hu, RT_ICON, name if isinstance(name, int) else ctypes.c_wchar_p(name), lang, None, 0)
    group_name, group_langs = old[RT_GROUP_ICON][0] if old[RT_GROUP_ICON] else (1, [1033])
    for name, langs in old[RT_GROUP_ICON]:
        for lang in langs:
            k32.UpdateResourceW(hu, RT_GROUP_ICON, name if isinstance(name, int) else ctypes.c_wchar_p(name), lang, None, 0)
    lang = group_langs[0] if group_langs else 1033
    grp = struct.pack("<HHH", 0, 1, count)
    for i, (w, h, cc, res, planes, bpp, size, blob) in enumerate(entries):
        icon_id = i + 1
        buf = ctypes.create_string_buffer(blob, len(blob))
        if not k32.UpdateResourceW(hu, RT_ICON, icon_id, lang, buf, len(blob)):
            raise SystemExit("UpdateResource icon failed %d" % ctypes.get_last_error())
        grp += struct.pack("<BBBBHHIH", w, h, cc, res, planes, bpp, size, icon_id)
    gbuf = ctypes.create_string_buffer(grp, len(grp))
    gname = group_name if isinstance(group_name, int) else ctypes.c_wchar_p(group_name)
    if not k32.UpdateResourceW(hu, RT_GROUP_ICON, gname, lang, gbuf, len(grp)):
        raise SystemExit("UpdateResource group failed %d" % ctypes.get_last_error())
    if not k32.EndUpdateResourceW(hu, False):
        raise SystemExit("EndUpdateResource failed %d" % ctypes.get_last_error())
    print("icon set:", count, "sizes; group", group_name, "lang", lang, "old icons", len(old[RT_ICON]))


main(sys.argv[1], sys.argv[2])
