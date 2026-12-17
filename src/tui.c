/* Copyright (c) 2026 hors<horsicq@gmail.com>. SPDX-License-Identifier: MIT */
/* cxleviewer-tui: the terminal viewer. */
#include "app.h"

#include <xxformatviewer/xxfv_console.h>
#include <xxformatviewer/xxfv_shell.h>

int main(int argc, char **argv)
{
    int count = 0, result;
    char **arguments = xxfv_utf8_arguments(argc, argv, &count);
    result = xxfv_shell_run(&cxleviewer_app, count, arguments, XXWIDGETS_BACKEND_TUI);
    xxfv_free_arguments(arguments, argv);
    return result;
}
