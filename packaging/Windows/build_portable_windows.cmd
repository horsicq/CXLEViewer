@echo off
setlocal EnableExtensions
rem Build, test and package CXLEViewer: console, GUI and TUI, Release.
rem Usage: build_portable_windows.cmd [x64 win64 ^| Win32 win32 ^| ARM64 winarm64] [--skip-tests]
rem For Ninja run from an MSVC developer prompt and set CMAKE_GENERATOR_NAME=Ninja.
rem BUILD_DIR and OUTPUT_DIR select directories. PACKAGE_OUTPUT_DIR aliases OUTPUT_DIR.
rem Dependency and test environment variables below are quoted CMake cache arguments.
rem CPack creates a fresh ZIP. The installed folder may retain old files on reruns.
set "CMAKE_PLATFORM=%~1"
set "PACKAGE_SUFFIX=%~2"
if not defined CMAKE_PLATFORM set "CMAKE_PLATFORM=x64"
if not defined PACKAGE_SUFFIX set "PACKAGE_SUFFIX=win64"
set "VALID_PLATFORM="
if /I "%CMAKE_PLATFORM%"=="x64" if /I "%PACKAGE_SUFFIX%"=="win64" set "VALID_PLATFORM=1"
if /I "%CMAKE_PLATFORM%"=="Win32" if /I "%PACKAGE_SUFFIX%"=="win32" set "VALID_PLATFORM=1"
if /I "%CMAKE_PLATFORM%"=="ARM64" if /I "%PACKAGE_SUFFIX%"=="winarm64" set "VALID_PLATFORM=1"
if not defined VALID_PLATFORM (
    echo Unsupported platform/suffix pair: %CMAKE_PLATFORM% %PACKAGE_SUFFIX%
    exit /b 2
)
set "RUN_TESTS=1"
if /I "%~3"=="--skip-tests" set "RUN_TESTS="
if not "%~3"=="" if /I not "%~3"=="--skip-tests" exit /b 2
for %%I in ("%~dp0..\..") do set "PROJECT_ROOT=%%~fI"
if not defined BUILD_DIR set "BUILD_DIR=%PROJECT_ROOT%\build\packaging-Windows-%PACKAGE_SUFFIX%"
if not defined OUTPUT_DIR if defined PACKAGE_OUTPUT_DIR set "OUTPUT_DIR=%PACKAGE_OUTPUT_DIR%"
if not defined OUTPUT_DIR set "OUTPUT_DIR=%PROJECT_ROOT%\release"
if not defined CMAKE_GENERATOR_NAME set "CMAKE_GENERATOR_NAME=Visual Studio 17 2022"
if not exist "%PROJECT_ROOT%\release_version.txt" exit /b 1
set /p RELEASE_VERSION=<"%PROJECT_ROOT%\release_version.txt"
set "PACKAGE_NAME=cxleviewer_%PACKAGE_SUFFIX%_portable_%RELEASE_VERSION%"
set "PACKAGE_DIR=%OUTPUT_DIR%\%PACKAGE_NAME%"
set "EXTRA_ARGS="
if defined XXFORMATVIEWER_SOURCE_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_SOURCE_DIR=%XXFORMATVIEWER_SOURCE_DIR%""
if defined XXFORMATVIEWER_XXFCLIB_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_XXFCLIB_DIR=%XXFORMATVIEWER_XXFCLIB_DIR%""
if defined XXFORMATVIEWER_XXDATASTRUCTS_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_XXDATASTRUCTS_DIR=%XXFORMATVIEWER_XXDATASTRUCTS_DIR%""
if defined XXFORMATVIEWER_XXDEMANGLE_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_XXDEMANGLE_DIR=%XXFORMATVIEWER_XXDEMANGLE_DIR%""
if defined XXFORMATVIEWER_CDISASM_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_CDISASM_DIR=%XXFORMATVIEWER_CDISASM_DIR%""
if defined XXFORMATVIEWER_XXWIDGETS_DIR set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_XXWIDGETS_DIR=%XXFORMATVIEWER_XXWIDGETS_DIR%""
if defined CXLEVIEWER_TEST_FILES set "EXTRA_ARGS=%EXTRA_ARGS% "-DCXLEVIEWER_TEST_FILES=%CXLEVIEWER_TEST_FILES%""
if defined CXLEVIEWER_PYTHON set "EXTRA_ARGS=%EXTRA_ARGS% "-DCXLEVIEWER_PYTHON=%CXLEVIEWER_PYTHON%""
if defined XXFORMATVIEWER_TEST_FILE set "EXTRA_ARGS=%EXTRA_ARGS% "-DXXFORMATVIEWER_TEST_FILE=%XXFORMATVIEWER_TEST_FILE%""
set "TEST_ARG=-DBUILD_TESTING=ON"
if not defined RUN_TESTS set "TEST_ARG=-DBUILD_TESTING=OFF"
if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"
if errorlevel 1 exit /b 1
if /I "%CMAKE_GENERATOR_NAME%"=="Ninja" (
    cmake -S "%PROJECT_ROOT%" -B "%BUILD_DIR%" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCXLEVIEWER_BUILD_CONSOLE=ON -DCXLEVIEWER_BUILD_GUI=ON -DCXLEVIEWER_BUILD_TUI=ON %TEST_ARG% %EXTRA_ARGS%
) else (
    cmake -S "%PROJECT_ROOT%" -B "%BUILD_DIR%" -G "%CMAKE_GENERATOR_NAME%" -A "%CMAKE_PLATFORM%" -DCMAKE_BUILD_TYPE=Release -DCXLEVIEWER_BUILD_CONSOLE=ON -DCXLEVIEWER_BUILD_GUI=ON -DCXLEVIEWER_BUILD_TUI=ON %TEST_ARG% %EXTRA_ARGS%
)
if errorlevel 1 exit /b 1
rem Validate the generated architecture/name before building or installing.
rem A stale archive must never hide an architecture mismatch in a Ninja prompt.
findstr /L /X /C:"set(CPACK_PACKAGE_FILE_NAME \"%PACKAGE_NAME%\")" "%BUILD_DIR%\CPackConfig.cmake" >NUL
if errorlevel 1 (
    echo Configured package name does not match the requested platform: %PACKAGE_NAME%
    echo Use the matching MSVC developer prompt or select the correct platform/suffix pair.
    exit /b 1
)
cmake --build "%BUILD_DIR%" --config Release --parallel
if errorlevel 1 exit /b 1
if defined RUN_TESTS (
    ctest --test-dir "%BUILD_DIR%" -C Release --output-on-failure
    if errorlevel 1 exit /b 1
)
cmake --install "%BUILD_DIR%" --config Release --prefix "%PACKAGE_DIR%"
if errorlevel 1 exit /b 1
for %%A in (cxleviewer.exe cxleviewer-gui.exe cxleviewer-tui.exe) do (
    if not exist "%PACKAGE_DIR%\bin\%%A" exit /b 1
    "%PACKAGE_DIR%\bin\%%A" --version
    if errorlevel 1 exit /b 1
)
if not exist "%PACKAGE_DIR%\share\doc\CXLEViewer\README.md" exit /b 1
if not exist "%PACKAGE_DIR%\share\doc\CXLEViewer\LICENSE" exit /b 1
cpack --config "%BUILD_DIR%\CPackConfig.cmake" -G ZIP -C Release -B "%BUILD_DIR%\cpack" -D "CPACK_OUTPUT_FILE_PREFIX=%OUTPUT_DIR%"
if errorlevel 1 exit /b 1
if not exist "%OUTPUT_DIR%\%PACKAGE_NAME%.zip" exit /b 1
echo Portable folder: %PACKAGE_DIR%
echo Portable ZIP: %OUTPUT_DIR%\%PACKAGE_NAME%.zip
endlocal
