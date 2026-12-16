foreach(required_variable SOURCE_DIR BINARY_DIR)
    if(NOT DEFINED ${required_variable})
        message(FATAL_ERROR
            "CompilerCacheClassifierTest.cmake: ${required_variable} must be set")
    endif()
endforeach()

include("${SOURCE_DIR}/cmake/MddlogCompilerCache.cmake")

foreach(case
        "cppmcache version 0.7.0\n|cppmcache|0.7.0"
        "ccache version 4.11.3\nFeatures: file-storage\n|ccache|4.11.3"
        "cppmcache version 0.7.0-rc.1\n|cppmcache|0.7.0-rc.1"
        "sccache 0.10.0\n|other|"
        "not-cppmcache version 9.9\n|other|")
    string(REPLACE "|" ";" fields "${case}")
    list(GET fields 0 banner)
    list(GET fields 1 expected_kind)
    list(LENGTH fields field_count)
    set(expected_version "")
    if(field_count GREATER 2)
        list(GET fields 2 expected_version)
    endif()
    mddlog_parse_cache_banner("${banner}" kind version)
    if(NOT kind STREQUAL "${expected_kind}" OR NOT version STREQUAL "${expected_version}")
        message(FATAL_ERROR
            "Banner '${banner}' read as '${kind}' '${version}', expected '${expected_kind}' '${expected_version}'")
    endif()
endforeach()

foreach(case
        "cppmcache|cppmcache|0.7.0|ON"
        "cppmcache|cppmcache|0.6.0|OFF"
        "cppmcache|cppmcache|0.7.0-rc.1|OFF"
        "cppmcache|other|none|OFF"
        "cppmcache|ccache|4.11.3|OFF"
        "ccache|ccache|4.11.3|ON"
        "sccache|other|none|ON"
        "explicit|cppmcache|0.6.0|OFF")
    string(REPLACE "|" ";" fields "${case}")
    list(GET fields 0 name)
    list(GET fields 1 kind)
    list(GET fields 2 version)
    list(GET fields 3 expected)
    mddlog_cache_is_usable("${name}" "${kind}" "${version}" usable)
    if(NOT usable STREQUAL "${expected}")
        message(FATAL_ERROR "Cache candidate '${case}' read as usable=${usable}")
    endif()
endforeach()

foreach(case
        "ccache|ccache"
        "/usr/bin/ccache|ccache"
        "C:/tools/sccache.exe|sccache"
        "$<$<CXX_COMPILER_ID:Clang>:ccache>|ccache"
        "cppmcache|"
        "/opt/bin/cppmcache|"
        "distcc|"
        "/home/ccache/bin/wrapper|")
    string(REPLACE "|" ";" fields "${case}")
    list(GET fields 0 launcher)
    list(LENGTH fields field_count)
    set(expected "")
    if(field_count GREATER 1)
        list(GET fields 1 expected)
    endif()
    mddlog_launcher_module_unaware_cache("${launcher}" name)
    if(NOT name STREQUAL "${expected}")
        message(FATAL_ERROR "Launcher '${launcher}' read as '${name}', expected '${expected}'")
    endif()
endforeach()
mddlog_launcher_module_unaware_cache("cmake;-E;env;A=1;ccache" name)
if(NOT name STREQUAL "ccache")
    message(FATAL_ERROR "A wrapped ccache launcher was not recognised")
endif()

set(fixture_directory "${BINARY_DIR}/compiler-cache-classifier")
file(REMOVE_RECURSE "${fixture_directory}")
file(MAKE_DIRECTORY "${fixture_directory}/bmis")
file(WRITE "${fixture_directory}/bmis/first.pcm" "first-bmi")
file(WRITE "${fixture_directory}/bmis/second.pcm" "second-bmi")

mddlog_analyze_clang_module_map(
    "" "${fixture_directory}" empty_cacheable empty_bmis)
if(NOT empty_cacheable OR empty_bmis)
    message(FATAL_ERROR "An empty module map must remain cacheable without extra files")
endif()

mddlog_analyze_clang_module_map(
    "-fmodule-file=first=bmis/first.pcm\n-fmodule-file=bmis/second.pcm"
    "${fixture_directory}" imports_cacheable imported_bmis)
if(NOT imports_cacheable)
    message(FATAL_ERROR "A complete Clang import map must be cacheable")
endif()
list(LENGTH imported_bmis imported_bmi_count)
if(NOT imported_bmi_count EQUAL 2)
    message(FATAL_ERROR
        "Expected two imported BMIs, found ${imported_bmi_count}: ${imported_bmis}")
endif()
foreach(imported_bmi IN LISTS imported_bmis)
    if(NOT IS_ABSOLUTE "${imported_bmi}" OR NOT EXISTS "${imported_bmi}")
        message(FATAL_ERROR "Imported BMI was not resolved to an existing absolute path: ${imported_bmi}")
    endif()
endforeach()

foreach(unsafe_map
        "-x c++-module\n-fmodule-output=bmis/provider.pcm"
        "-fmodule-file=missing=bmis/missing.pcm"
        "-fmodule-file=first=bmis/first.pcm\n-unknown-module-option")
    mddlog_analyze_clang_module_map(
        "${unsafe_map}" "${fixture_directory}" unsafe_cacheable unsafe_bmis)
    if(unsafe_cacheable OR unsafe_bmis)
        message(FATAL_ERROR
            "An incomplete, provider, or unknown module map must bypass the cache: ${unsafe_map}")
    endif()
endforeach()

set(extra_file_paths "C:/first.pcm" "D:/second.pcm")
mddlog_join_ccache_extra_files("${extra_file_paths}" FALSE unix_extra_files)
if(NOT unix_extra_files STREQUAL "C:/first.pcm:D:/second.pcm")
    message(FATAL_ERROR "Unexpected Unix ccache path list: ${unix_extra_files}")
endif()

mddlog_join_ccache_extra_files("${extra_file_paths}" TRUE windows_extra_files)
if(NOT windows_extra_files STREQUAL "C:/first.pcm;D:/second.pcm")
    message(FATAL_ERROR "Unexpected Windows ccache path list: ${windows_extra_files}")
endif()

foreach(unsafe_argument
        "Api.cppm"
        "-fprebuilt-module-path=bmis"
        "-fmodules-cache-path=cache"
        "-fmodule-map-file=modules.map"
        "-fno-module-lazy"
        "/experimental:module"
        "-working-directory=elsewhere"
        "-working-directory"
        "@compile.rsp"
        "/reference:Api=Api.ifc")
    mddlog_argument_requires_cache_bypass("${unsafe_argument}" requires_bypass)
    if(NOT requires_bypass)
        message(FATAL_ERROR "Module-affecting argument did not require bypass: ${unsafe_argument}")
    endif()
endforeach()
foreach(safe_argument "Consumer.cpp" "-Wall" "@Consumer.cpp.o.modmap")
    mddlog_argument_requires_cache_bypass("${safe_argument}" requires_bypass)
    if(requires_bypass)
        message(FATAL_ERROR "Cache-neutral argument unexpectedly required bypass: ${safe_argument}")
    endif()
endforeach()

set(argument_probe "${fixture_directory}/ArgumentProbe.cmake")
file(WRITE "${argument_probe}" [=[
if(NOT CMAKE_ARGC EQUAL 7 OR
   NOT CMAKE_ARGV3 STREQUAL "a;b" OR
   NOT CMAKE_ARGV4 STREQUAL "" OR
   NOT CMAKE_ARGV5 STREQUAL "extra_files_to_hash=C:/first.pcm;D:/second.pcm" OR
   NOT CMAKE_ARGV6 STREQUAL "x]]y")
    message(FATAL_ERROR
        "Argument round-trip failed: argc=${CMAKE_ARGC}, '${CMAKE_ARGV3}', '${CMAKE_ARGV4}', "
        "'${CMAKE_ARGV5}', '${CMAKE_ARGV6}'")
endif()
]=])
set(argument_probe_code "execute_process(COMMAND")
mddlog_append_bracket_argument("${argument_probe_code}" "${CMAKE_COMMAND}" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}"
    "-DMDDLOG_CACHE_BINARY=${CMAKE_COMMAND}" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-DMDDLOG_CACHE_KIND=other"
    argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-DMDDLOG_CACHE_COMPILER_ID=Clang"
    argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-DMDDLOG_CACHE_CAN_HASH_BMIS=OFF"
    argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-P" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}"
    "${SOURCE_DIR}/cmake/MddlogCompilerCacheLauncher.cmake" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "--" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-E" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "env" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "${CMAKE_COMMAND}" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "-P" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "${argument_probe}" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "a;b" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}"
    "extra_files_to_hash=${windows_extra_files}" argument_probe_code)
mddlog_append_bracket_argument("${argument_probe_code}" "x]]y" argument_probe_code)
string(APPEND argument_probe_code " RESULT_VARIABLE argument_probe_result)")
cmake_language(EVAL CODE "${argument_probe_code}")
if(NOT argument_probe_result EQUAL 0)
    message(FATAL_ERROR "Exact launcher argument round-trip failed: ${argument_probe_result}")
endif()

set(exit_probe "${fixture_directory}/Exit130.cmake")
file(WRITE "${exit_probe}" "cmake_language(EXIT 130)\n")
execute_process(
    COMMAND "${CMAKE_COMMAND}"
        "-DMDDLOG_CACHE_BINARY=${fixture_directory}/must-not-run"
        -DMDDLOG_CACHE_KIND=ccache
        -DMDDLOG_CACHE_COMPILER_ID=Clang
        -DMDDLOG_CACHE_CAN_HASH_BMIS=ON
        -P "${SOURCE_DIR}/cmake/MddlogCompilerCacheLauncher.cmake"
        -- "${CMAKE_COMMAND}" -P "${exit_probe}" Api.cppm
    RESULT_VARIABLE exit_probe_result)
if(NOT exit_probe_result EQUAL 130)
    message(FATAL_ERROR "Launcher changed child exit code 130 to ${exit_probe_result}")
endif()

message(STATUS "Compiler cache classifier: OK")
