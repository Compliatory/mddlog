# TestParentProjectRefusals.cmake
#
# A parent project consuming mddlog's source tree without the settings it must make before
# project() is refused at configure time with a message naming the missing setting (#152). The
# accepted path is SourceSubdirectoryConsumer / SourceArchiveConsumer (TestInstallConsumer.cmake).
#
# Run via: cmake -D BUILD_DIR=... -D SOURCE_DIR=... -D CXX_COMPILER=... -D CXX_COMPILER_ID=...
#              -D GENERATOR=... [-D CXX_FLAGS=...] [-D STDLIB_MODULES_JSON=...] [-D OSX_SYSROOT=...]
#              -P TestParentProjectRefusals.cmake

foreach(required_var BUILD_DIR SOURCE_DIR CXX_COMPILER CXX_COMPILER_ID GENERATOR)
    if(NOT DEFINED ${required_var})
        message(FATAL_ERROR "TestParentProjectRefusals.cmake: ${required_var} must be set with -D")
    endif()
endforeach()

set(work_dir "${BUILD_DIR}/_test_parent_refusals")
file(REMOVE_RECURSE "${work_dir}")

set(toolchain_arguments "-DCMAKE_CXX_COMPILER=${CXX_COMPILER}")
foreach(forwarded IN ITEMS CXX_FLAGS CXX_STDLIB_MODULES_JSON OSX_SYSROOT)
    string(REGEX REPLACE "^CXX_STDLIB" "STDLIB" variable "${forwarded}")
    if(DEFINED ${variable} AND NOT "${${variable}}" STREQUAL "")
        list(APPEND toolchain_arguments "-DCMAKE_${forwarded}=${${variable}}")
    endif()
endforeach()

set(gate "\
if(CMAKE_VERSION VERSION_GREATER_EQUAL \"4.3\")
    set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD \"451f2fe2-a8a2-47c3-bc32-94786d8fc91b\")
else()
    set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD \"d0edc3af-4c50-42ea-a356-e2862fe7a444\")
endif()
")
set(dialect "set(CMAKE_CXX_STANDARD 23)\nset(CMAKE_CXX_EXTENSIONS OFF)\n")

# check(<name> <before project()> <after project()> <expected text>)
function(check name before after expected)
    set(source "${work_dir}/${name}")
    file(WRITE "${source}/CMakeLists.txt" "\
cmake_minimum_required(VERSION 4.0.0)
${before}
project(MddlogParent LANGUAGES CXX)
${after}
add_subdirectory(\"${SOURCE_DIR}\" mddlog)
")
    execute_process(
        COMMAND "${CMAKE_COMMAND}" -S "${source}" -B "${source}/build" -G "${GENERATOR}"
                ${toolchain_arguments}
        RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE error)
    string(CONCAT combined "${output}" "${error}")
    # CMake wraps long messages; compare with whitespace collapsed.
    string(REGEX REPLACE "[ \t\r\n]+" " " combined "${combined}")
    if(result EQUAL 0)
        message(FATAL_ERROR "${name}: the parent configured successfully; a refusal was expected.")
    endif()
    string(FIND "${combined}" "${expected}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "${name}: refused without the expected text '${expected}':\n${combined}")
    endif()
    message(STATUS "${name}: refused as expected")
endfunction()

set(gate_message "CMAKE_EXPERIMENTAL_CXX_IMPORT_STD must be set before its project() call")
check(no-settings "" "" "${gate_message}")
check(gate-after-project "${dialect}" "${gate}" "${gate_message}")
if(CXX_COMPILER_ID STREQUAL "Clang")
    check(gnu-extensions "${gate}" "" "leaves CMAKE_CXX_EXTENSIONS on")
endif()
message(STATUS "TestParentProjectRefusals: OK")
