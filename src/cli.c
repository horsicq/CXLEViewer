/* Copyright (c) 2026 hors<horsicq@gmail.com>. SPDX-License-Identifier: MIT */
/* cxleviewer: the console viewer (options in xxfv_console.h). */
#include "app.h"

#include <xxformatviewer/xxfv_console.h>

int main(int argc, char **argv)
{
    int count = 0, result;
    char **arguments = xxfv_utf8_arguments(argc, argv, &count);
    result = xxfv_console_main(&cxleviewer_app, count, arguments);
    xxfv_free_arguments(arguments, argv);
    return result;
}
