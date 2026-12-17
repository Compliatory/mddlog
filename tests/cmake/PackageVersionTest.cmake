# What find_package accepts from a 0.x and from a 1.x package (#178, ADR-007), observed through
# find_package itself against a stub package holding the generated version file.
#   cmake -D SOURCE_DIR=<tree> -D WORK_DIR=<scratch> -P PackageVersionTest.cmake
cmake_minimum_required(VERSION 4.0.0)
if(NOT DEFINED SOURCE_DIR OR NOT DEFINED WORK_DIR)
    message(FATAL_ERROR "PackageVersionTest.cmake: SOURCE_DIR and WORK_DIR are required")
endif()
include("${SOURCE_DIR}/cmake/PackageVersion.cmake")
file(REMOVE_RECURSE "${WORK_DIR}")

# package version | requested version | expected
set(cases
    "0.4.2|0.4|accepted" "0.4.2|0.4.2|accepted" "0.4.2|0.3|refused" "0.4.2|0.5|refused" "0.4.2|1.0|refused"
    "1.2.0|1.0|accepted" "1.2.0|1.2|accepted" "1.2.0|1|accepted"
    "1.2.0|1.3|refused" "1.2.0|1.2.1|refused" "1.2.0|2.0|refused" "1.2.0|0.4|refused")
foreach(case IN LISTS cases)
    string(REPLACE "|" ";" fields "${case}")
    list(GET fields 0 packaged)
    list(GET fields 1 requested)
    list(GET fields 2 expected)
    set(prefix "${WORK_DIR}/${packaged}")
    mddlog_write_package_version("${prefix}/mddlogConfigVersion.cmake" "${packaged}")
    file(WRITE "${prefix}/mddlogConfig.cmake" "")
    unset(mddlog_DIR CACHE)
    set(mddlog_FOUND FALSE)
    find_package(mddlog ${requested} CONFIG QUIET PATHS "${prefix}" NO_DEFAULT_PATH)
    set(observed refused)
    if(mddlog_FOUND)
        set(observed accepted)
    endif()
    if(NOT observed STREQUAL expected)
        message(FATAL_ERROR "package ${packaged}, request ${requested}: ${observed}, expected ${expected}")
    endif()
    message(STATUS "package ${packaged}, request ${requested}: ${observed}")
endforeach()
