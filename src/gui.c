/* Copyright (c) 2026 hors<horsicq@gmail.com>. SPDX-License-Identifier: MIT */
/* cxleviewer-gui: the native viewer. */
#include "app.h"

#include <xxformatviewer/xxfv_console.h>
#include <xxformatviewer/xxfv_shell.h>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR command_line, int show_command)
{
    int count = 0, result;
    char *none[1] = {NULL};
    char **arguments = xxfv_utf8_arguments(0, none, &count);
    (void)instance;
    (void)previous;
    (void)command_line;
    (void)show_command;
    if (arguments == none) {
        MessageBoxW(NULL, L"Cannot read the command line.", L"CXLEViewer", MB_OK | MB_ICONERROR);
        return 2;
    }
    result = xxfv_shell_run(&cxleviewer_app, count, arguments, XXWIDGETS_BACKEND_NATIVE);
    xxfv_free_arguments(arguments, none);
    return result;
}
#else
int main(int argc, char **argv)
{
    return xxfv_shell_run(&cxleviewer_app, argc, argv, XXWIDGETS_BACKEND_NATIVE);
}
#endif
