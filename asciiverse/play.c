/* The av start program for Windows, <story>.exe beside the story: what the
 * start script asciiverse/play does on Linux and macOS. The story is named
 * after this program; the story file beside it is played by the
 * interpreter in lib\ that its extension calls for (Z-machine with Frotz,
 * Glulx with Glulxe, TADS with FrobTADS, Scott Adams .dat with ScottFree),
 * started in %APPDATA%\<story>, where saved games go (av replaces the
 * install folder on updates). Its own arguments are passed on, and the
 * interpreter's exit status is returned. TERM is cleared: the curses
 * library then draws through the Windows console.
 *
 *   cc -O2 -s -municode -o <story>.exe asciiverse/play.c
 */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>

#define CMDLEN 32768

/* append one argument to cmd, quoted the way CommandLineToArgvW reads it */
static void append_arg(wchar_t *cmd, size_t size, const wchar_t *arg)
{
    size_t n = wcslen(cmd);
    if (n)
        cmd[n++] = L' ';
    cmd[n++] = L'"';
    for (const wchar_t *p = arg;; p++) {
        size_t slashes = 0;
        while (*p == L'\\') {
            slashes++;
            p++;
        }
        if (*p == L'\0') {
            for (size_t i = 0; i < slashes * 2 && n < size - 2; i++)
                cmd[n++] = L'\\';
            break;
        }
        if (*p == L'"') {
            for (size_t i = 0; i < slashes * 2 + 1 && n < size - 2; i++)
                cmd[n++] = L'\\';
        } else {
            for (size_t i = 0; i < slashes && n < size - 2; i++)
                cmd[n++] = L'\\';
        }
        if (n < size - 2)
            cmd[n++] = *p;
    }
    cmd[n++] = L'"';
    cmd[n] = L'\0';
}

/* the first file in dir matching one of the patterns, into out */
static int find_story(const wchar_t *dir, wchar_t *out, size_t size)
{
    static const wchar_t *patterns[] = {
        L"*.z1", L"*.z2", L"*.z3", L"*.z4", L"*.z5", L"*.z6", L"*.z7",
        L"*.z8", L"*.zblorb", L"*.ulx", L"*.gblorb", L"*.t3", L"*.gam",
        L"*.dat",
    };
    for (size_t i = 0; i < sizeof patterns / sizeof *patterns; i++) {
        wchar_t glob[MAX_PATH];
        WIN32_FIND_DATAW fd;
        swprintf(glob, MAX_PATH, L"%ls%ls", dir, patterns[i]);
        HANDLE h = FindFirstFileW(glob, &fd);
        if (h == INVALID_HANDLE_VALUE)
            continue;
        FindClose(h);
        swprintf(out, size, L"%ls%ls", dir, fd.cFileName);
        return 1;
    }
    return 0;
}

static int ends_with(const wchar_t *s, const wchar_t *tail)
{
    size_t a = wcslen(s), b = wcslen(tail);
    return a >= b && _wcsicmp(s + a - b, tail) == 0;
}

/* ScottFree restores only from its command line: offer the saved games */
static void ask_restore(wchar_t *restore, size_t size)
{
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW(L"*", &fd);
    int any = 0;

    restore[0] = L'\0';
    if (h == INVALID_HANDLE_VALUE)
        return;
    do {
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
            continue;
        if (!any)
            wprintf(L"Saved games:\n");
        any = 1;
        wprintf(L"%ls\n", fd.cFileName);
    } while (FindNextFileW(h, &fd));
    FindClose(h);
    if (!any)
        return;
    wprintf(L"Name of the saved game to restore (Enter for a new game): ");
    fflush(stdout);
    if (!fgetws(restore, (int)size, stdin)) {
        restore[0] = L'\0';
        return;
    }
    restore[wcscspn(restore, L"\r\n")] = L'\0';
    if (restore[0] && GetFileAttributesW(restore) == INVALID_FILE_ATTRIBUTES) {
        wprintf(L"No saved game called %ls; starting a new game.\n", restore);
        restore[0] = L'\0';
        Sleep(1000);
    }
}

int wmain(int argc, wchar_t **argv)
{
    static wchar_t here[MAX_PATH], name[MAX_PATH], story[MAX_PATH];
    static wchar_t interp[MAX_PATH], saves[MAX_PATH], restore[MAX_PATH];
    static wchar_t cmd[CMDLEN];
    const wchar_t *lib;

    DWORD len = GetModuleFileNameW(NULL, here, MAX_PATH);
    if (len == 0 || len >= MAX_PATH)
        return 1;
    wchar_t *slash = wcsrchr(here, L'\\');
    if (!slash)
        return 1;
    swprintf(name, MAX_PATH, L"%ls", slash + 1);
    slash[1] = L'\0';
    wchar_t *dot = wcsrchr(name, L'.');
    if (dot && _wcsicmp(dot, L".exe") == 0)
        *dot = L'\0';

    if (!find_story(here, story, MAX_PATH)) {
        fwprintf(stderr, L"%ls: no story file in %ls\n", name, here);
        return 1;
    }
    if (ends_with(story, L".ulx") || ends_with(story, L".gblorb"))
        lib = L"glulxe.exe";
    else if (ends_with(story, L".t3") || ends_with(story, L".gam"))
        lib = L"frob.exe";
    else if (ends_with(story, L".dat"))
        lib = L"scottfree.exe";
    else
        lib = L"frotz.exe";
    swprintf(interp, MAX_PATH, L"%lslib\\%ls", here, lib);

    const wchar_t *appdata = _wgetenv(L"APPDATA");
    if (!appdata || !*appdata) {
        fwprintf(stderr, L"%ls: APPDATA is not set\n", name);
        return 1;
    }
    swprintf(saves, MAX_PATH, L"%ls\\%ls", appdata, name);
    CreateDirectoryW(saves, NULL);
    if (!SetCurrentDirectoryW(saves)) {
        fwprintf(stderr, L"%ls: cannot use %ls\n", name, saves);
        return 1;
    }

    cmd[0] = L'\0';
    append_arg(cmd, CMDLEN, interp);
    if (wcscmp(lib, L"frob.exe") == 0)
        append_arg(cmd, CMDLEN, L"-d");  /* saves here, not by the story */
    for (int i = 1; i < argc; i++)
        append_arg(cmd, CMDLEN, argv[i]);
    append_arg(cmd, CMDLEN, story);
    if (wcscmp(lib, L"scottfree.exe") == 0) {
        DWORD mode;
        if (GetConsoleMode(GetStdHandle(STD_INPUT_HANDLE), &mode))
            ask_restore(restore, MAX_PATH);
        if (restore[0])
            append_arg(cmd, CMDLEN, restore);
    }

    SetEnvironmentVariableW(L"TERM", NULL);

    STARTUPINFOW si = { sizeof si };
    PROCESS_INFORMATION pi;
    if (!CreateProcessW(interp, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) {
        fwprintf(stderr, L"%ls: cannot start %ls (error %lu)\n",
                 name, interp, GetLastError());
        return 1;
    }
    /* Ctrl+C belongs to the interpreter; the start program just waits */
    SetConsoleCtrlHandler(NULL, TRUE);
    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 1;
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return (int)code;
}
