# CheckParentProject.cmake
#
# mddlog consumed from source (add_subdirectory, FetchContent) by a project that already enabled
# CXX: its project() has fixed the toolchain detection and the dialect of the `std` module, so
# mddlog's own settings come too late (#152). Name what the parent has to set instead of letting
# the build fail later on a message that blames the toolchain. Included by the top-level
# CMakeLists.txt before it sets any of these variables, while the parent's values are visible.
#
# A top-level mddlog build has not called project() yet and is not concerned. MSVC is left alone:
# mddlog builds there without CMake's import std metadata.

get_property(_mddlog_enabled_languages GLOBAL PROPERTY ENABLED_LANGUAGES)
if(NOT "CXX" IN_LIST _mddlog_enabled_languages OR CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
    return()
endif()

if(CMAKE_VERSION VERSION_GREATER_EQUAL "4.3")
    set(_mddlog_import_std_gate "451f2fe2-a8a2-47c3-bc32-94786d8fc91b")
else()
    set(_mddlog_import_std_gate "d0edc3af-4c50-42ea-a356-e2862fe7a444")
endif()
string(CONCAT _mddlog_parent_remedy
    "Set these in the parent project BEFORE its project() call (before CXX is enabled), then "
    "configure a fresh build directory (the detection is cached):\n"
    "  set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD \"${_mddlog_import_std_gate}\")\n"
    "  set(CMAKE_CXX_STANDARD 23)\n"
    "  set(CMAKE_CXX_EXTENSIONS OFF)\n"
    "See docs/consumer-requirements.md.")

# CMake 4.0-4.2 leaves the list empty without the gate; 4.3 lists the dialects and records why they
# are unusable in the error message.
if(NOT 23 IN_LIST CMAKE_CXX_COMPILER_IMPORT_STD OR
   CMAKE_CXX_COMPILER_IMPORT_STD_ERROR_MESSAGE MATCHES "not enabled when detecting")
    message(FATAL_ERROR
        "mddlog: the parent project enabled CXX without usable C++23 `import std`: "
        "CMAKE_EXPERIMENTAL_CXX_IMPORT_STD must be set before its project() call. If it already "
        "is, either the build directory predates it or the toolchain has no `import std` "
        "(CMAKE_CXX_COMPILER_IMPORT_STD='${CMAKE_CXX_COMPILER_IMPORT_STD}' "
        "${CMAKE_CXX_COMPILER_IMPORT_STD_ERROR_MESSAGE}).\n"
        "${_mddlog_parent_remedy}")
endif()

# Clang refuses a `std` BMI built with GNU extensions in mddlog's -std=c++23 compilations. An unset
# variable means extensions are on.
if(CMAKE_CXX_COMPILER_ID STREQUAL "Clang" AND
   (NOT DEFINED CMAKE_CXX_EXTENSIONS OR CMAKE_CXX_EXTENSIONS))
    message(FATAL_ERROR
        "mddlog: the parent project leaves CMAKE_CXX_EXTENSIONS on, so the `std` module would be "
        "built with GNU extensions that mddlog's modules reject.\n"
        "${_mddlog_parent_remedy}")
endif()
