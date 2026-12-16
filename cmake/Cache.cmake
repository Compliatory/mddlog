include("${CMAKE_CURRENT_LIST_DIR}/MddlogCompilerCache.cmake")

option(ENABLE_CACHE "Enable a compiler cache if available" ON)
set(CACHE_OPTION
    "auto"
    CACHE STRING "Compiler cache to be used; auto prefers cppmcache, then ccache")
set(CACHE_BINARY "" CACHE FILEPATH
    "Compiler cache executable override; empty searches for CACHE_OPTION")
set(CACHE_OPTION_VALUES "auto" "cppmcache" "ccache" "sccache")
set_property(CACHE CACHE_OPTION PROPERTY STRINGS ${CACHE_OPTION_VALUES})
list(FIND CACHE_OPTION_VALUES "${CACHE_OPTION}" CACHE_OPTION_INDEX)

# These cache entries are the explicit contract consumed by tests/CMakeLists.txt. Reset them on
# every configure so normal early-return paths cannot leave stale capability state behind.
set(MDDLOG_CACHE_BINARY "" CACHE INTERNAL "Resolved compiler cache executable" FORCE)
set(MDDLOG_CACHE_KIND "disabled" CACHE INTERNAL "Resolved compiler cache kind" FORCE)
set(MDDLOG_CACHE_CAN_HASH_BMIS OFF CACHE INTERNAL
    "Whether the compiler cache accepts per-compilation BMI inputs" FORCE)

if(NOT ENABLE_CACHE)
    return()
endif()

# A launcher chosen by the user or by a parent project is theirs: do not replace it. ccache and
# sccache are the exception: used bare they would serve objects built against a stale module
# interface, so they are selected here and get the guards below.
if(CMAKE_CXX_COMPILER_LAUNCHER)
    mddlog_launcher_module_unaware_cache("${CMAKE_CXX_COMPILER_LAUNCHER}" mddlog_launcher_cache)
    if(NOT mddlog_launcher_cache)
        message(STATUS
            "Compiler launcher already set to '${CMAKE_CXX_COMPILER_LAUNCHER}'; mddlog adds no compiler cache")
        return()
    endif()
    message(STATUS
        "Compiler launcher '${CMAKE_CXX_COMPILER_LAUNCHER}' runs ${mddlog_launcher_cache}: replaced by mddlog's guarded ${mddlog_launcher_cache}")
    set(CACHE_OPTION "${mddlog_launcher_cache}")
    # A plain path names the executable to guard; a name or a longer command is searched instead.
    if(NOT CACHE_BINARY AND IS_ABSOLUTE "${CMAKE_CXX_COMPILER_LAUNCHER}" AND
       EXISTS "${CMAKE_CXX_COMPILER_LAUNCHER}")
        set(CACHE_BINARY "${CMAKE_CXX_COMPILER_LAUNCHER}")
    endif()
endif()

if(CACHE_OPTION_INDEX EQUAL -1)
    message(STATUS
        "Using custom compiler cache system: '${CACHE_OPTION}', explicitly supported entries are ${CACHE_OPTION_VALUES}")
endif()

function(mddlog_probe_cache binary out_kind out_version)
    execute_process(
        COMMAND "${binary}" --version
        RESULT_VARIABLE probe_result
        OUTPUT_VARIABLE probe_stdout
        ERROR_VARIABLE probe_stderr
    )
    set(kind "other")
    set(version "")
    if(probe_result EQUAL 0)
        mddlog_parse_cache_banner("${probe_stdout}\n${probe_stderr}" kind version)
    endif()
    set("${out_kind}" "${kind}" PARENT_SCOPE)
    set("${out_version}" "${version}" PARENT_SCOPE)
endfunction()

set(mddlog_resolved_cache_binary "")
if(CACHE_BINARY)
    if(NOT EXISTS "${CACHE_BINARY}")
        message(FATAL_ERROR
            "CACHE_BINARY was explicitly set to '${CACHE_BINARY}', which does not exist. Fix the "
            "path, or clear CACHE_BINARY to search for '${CACHE_OPTION}' automatically.")
    endif()
    set(mddlog_resolved_cache_binary "${CACHE_BINARY}")
    mddlog_probe_cache("${mddlog_resolved_cache_binary}" mddlog_cache_kind mddlog_cache_version)
else()
    if(CACHE_OPTION STREQUAL "auto")
        set(mddlog_cache_candidates cppmcache ccache)
    else()
        set(mddlog_cache_candidates "${CACHE_OPTION}")
    endif()
    foreach(mddlog_cache_candidate IN LISTS mddlog_cache_candidates)
        # A missing cache is never an error, including under CMAKE_FIND_REQUIRED.
        block(PROPAGATE mddlog_found_cache)
            set(CMAKE_FIND_REQUIRED OFF)
            find_program(mddlog_found_cache NAMES "${mddlog_cache_candidate}" NO_CACHE)
        endblock()
        if(mddlog_found_cache)
            mddlog_probe_cache("${mddlog_found_cache}" mddlog_cache_kind mddlog_cache_version)
            mddlog_cache_is_usable("${mddlog_cache_candidate}" "${mddlog_cache_kind}"
                "${mddlog_cache_version}" mddlog_cache_usable)
            if(mddlog_cache_usable)
                set(mddlog_resolved_cache_binary "${mddlog_found_cache}")
                break()
            endif()
            message(WARNING
                "${mddlog_found_cache} does not answer as cppmcache ${MDDLOG_CPPMCACHE_MINIMUM_VERSION} or later. Not using it")
        endif()
        unset(mddlog_found_cache)
    endforeach()
    unset(mddlog_found_cache)
endif()

if(NOT mddlog_resolved_cache_binary)
    if(CACHE_OPTION STREQUAL "auto")
        message(WARNING
            "ENABLE_CACHE is ON but neither cppmcache ${MDDLOG_CPPMCACHE_MINIMUM_VERSION}+ nor ccache was found. Not using a cache")
    else()
        message(WARNING "${CACHE_OPTION} is enabled but was not found. Not using it")
    endif()
    return()
endif()

if(CACHE_BINARY)
    # The override is held to what its option or its name claims; any other executable is custom.
    set(mddlog_cache_name "${CACHE_OPTION}")
    if(NOT mddlog_cache_name STREQUAL "cppmcache")
        get_filename_component(mddlog_cache_name "${CACHE_BINARY}" NAME_WE)
    endif()
    mddlog_cache_is_usable("${mddlog_cache_name}" "${mddlog_cache_kind}" "${mddlog_cache_version}"
        mddlog_cache_usable)
    if(NOT mddlog_cache_usable)
        message(WARNING
            "${CACHE_BINARY} does not answer as cppmcache ${MDDLOG_CPPMCACHE_MINIMUM_VERSION} or later. Not using it")
        return()
    endif()
endif()

set(MDDLOG_CACHE_BINARY "${mddlog_resolved_cache_binary}"
    CACHE INTERNAL "Resolved compiler cache executable" FORCE)
set(MDDLOG_CACHE_KIND "${mddlog_cache_kind}" CACHE INTERNAL "Resolved compiler cache kind" FORCE)

# cppmcache reads imported BMIs itself and restores a provider's object with its BMI, so it is the
# launcher as it stands: none of the ccache guards below apply.
if(MDDLOG_CACHE_KIND STREQUAL "cppmcache")
    set(CMAKE_CXX_COMPILER_LAUNCHER "${MDDLOG_CACHE_BINARY}")
    message(STATUS "cppmcache ${mddlog_cache_version} found: module compilations are cached")
    return()
endif()

# Ccache still does not understand C++20 named-module dependency state. In particular, neither
# depend_mode nor sloppiness=modules adds imported BMIs to an object's key. The launcher below
# therefore compiles module providers directly and, on Clang, hashes every imported BMI before
# caching a consumer. Other named-module command formats fail closed to a direct compilation;
# ordinary translation units remain eligible for the selected cache.
# Per-compilation configuration, used for extra_files_to_hash, arrived in ccache 4.8.
if(MDDLOG_CACHE_KIND STREQUAL "ccache" AND mddlog_cache_version VERSION_GREATER_EQUAL "4.8")
    set(MDDLOG_CACHE_CAN_HASH_BMIS ON CACHE INTERNAL
        "Whether the compiler cache accepts per-compilation BMI inputs" FORCE)
endif()

set(CMAKE_CXX_COMPILER_LAUNCHER
    "${CMAKE_COMMAND}"
    "-DMDDLOG_CACHE_BINARY=${MDDLOG_CACHE_BINARY}"
    "-DMDDLOG_CACHE_KIND=${MDDLOG_CACHE_KIND}"
    "-DMDDLOG_CACHE_COMPILER_ID=${CMAKE_CXX_COMPILER_ID}"
    "-DMDDLOG_CACHE_CAN_HASH_BMIS=${MDDLOG_CACHE_CAN_HASH_BMIS}"
    -P "${CMAKE_CURRENT_LIST_DIR}/MddlogCompilerCacheLauncher.cmake"
    --
)

if(MDDLOG_CACHE_KIND STREQUAL "ccache" AND
   CMAKE_CXX_COMPILER_ID STREQUAL "Clang" AND
   MDDLOG_CACHE_CAN_HASH_BMIS)
    message(STATUS
        "ccache ${mddlog_cache_version} found: module providers compile directly; Clang module consumers hash imported BMIs; other compilations remain cache-eligible")
else()
    message(STATUS
        "${mddlog_resolved_cache_binary} found: named-module compilations bypass the cache; other compilations remain cache-eligible")
endif()
