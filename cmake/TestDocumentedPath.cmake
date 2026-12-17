# Follows one documented consumer path (#176) from an empty directory: the quoted CMakeLists.txt and
# main.cpp are copied there, and mddlog is provided only the way the path says.
#   installed     the package installed from BUILD_DIR, found through CMAKE_PREFIX_PATH;
#   subdirectory  a source archive extracted as ./mddlog, added with add_subdirectory();
#   fetchcontent  the same archive, fetched with FetchContent.
foreach(required_var PATH_KIND BUILD_DIR SOURCE_DIR CXX_COMPILER GENERATOR)
    if(NOT DEFINED ${required_var} OR "${${required_var}}" STREQUAL "")
        message(FATAL_ERROR "TestDocumentedPath.cmake: ${required_var} must be set with -D")
    endif()
endforeach()
if(NOT PATH_KIND MATCHES "^(installed|subdirectory|fetchcontent)$")
    message(FATAL_ERROR "PATH_KIND must be installed, subdirectory or fetchcontent")
endif()
# Only the source paths package an archive.
if(NOT PATH_KIND STREQUAL "installed" AND "${PYTHON}" STREQUAL "")
    message(FATAL_ERROR "PATH_KIND=${PATH_KIND} needs -D PYTHON=<interpreter>")
endif()

set(work_dir "${BUILD_DIR}/_test_documented_${PATH_KIND}")
set(application "${work_dir}/application")
file(REMOVE_RECURSE "${work_dir}")
file(MAKE_DIRECTORY "${application}")
file(COPY "${SOURCE_DIR}/tests/consumer/documented/${PATH_KIND}/CMakeLists.txt"
    "${SOURCE_DIR}/tests/consumer/documented/main.cpp" DESTINATION "${application}")

function(run_step description)
    execute_process(COMMAND ${ARGN} RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE error)
    if(NOT result EQUAL 0)
        message(FATAL_ERROR "documented ${PATH_KIND}: ${description} failed (${result}):\n${output}\n${error}")
    endif()
endfunction()

# Only the toolchain choices of the tested build are forwarded; nothing about mddlog's location.
set(arguments "-DCMAKE_CXX_COMPILER=${CXX_COMPILER}")
foreach(forwarded IN ITEMS AR RANLIB STDLIB_MODULES_JSON OSX_SYSROOT CXX_FLAGS)
    set(cmake_names_AR CMAKE_AR)
    set(cmake_names_RANLIB CMAKE_RANLIB)
    set(cmake_names_STDLIB_MODULES_JSON CMAKE_CXX_STDLIB_MODULES_JSON)
    set(cmake_names_OSX_SYSROOT CMAKE_OSX_SYSROOT)
    set(cmake_names_CXX_FLAGS CMAKE_CXX_FLAGS)
    if(DEFINED ${forwarded} AND NOT "${${forwarded}}" STREQUAL "")
        list(APPEND arguments "-D${cmake_names_${forwarded}}=${${forwarded}}")
    endif()
endforeach()
set(config_arguments)
if(DEFINED CONFIG AND NOT CONFIG STREQUAL "")
    list(APPEND arguments "-DCMAKE_BUILD_TYPE=${CONFIG}")
    set(config_arguments --config "${CONFIG}")
endif()

if(PATH_KIND STREQUAL "installed")
    run_step("cmake --install" "${CMAKE_COMMAND}" --install "${BUILD_DIR}" --prefix "${work_dir}/prefix" ${config_arguments})
    list(APPEND arguments "-DCMAKE_PREFIX_PATH=${work_dir}/prefix")
else()
    run_step("scripts/package-source.py" "${PYTHON}" -B "${SOURCE_DIR}/scripts/package-source.py"
        --worktree --output "${work_dir}/dist")
    file(GLOB archive "${work_dir}/dist/mddlog-*-src.tar.gz")
    list(LENGTH archive archive_count)
    if(NOT archive_count EQUAL 1)
        message(FATAL_ERROR "documented ${PATH_KIND}: expected one source archive, found '${archive}'")
    endif()
    if(PATH_KIND STREQUAL "fetchcontent")
        list(APPEND arguments "-DMDDLOG_ARCHIVE=${archive}")
    else()
        file(MAKE_DIRECTORY "${work_dir}/extracted")
        run_step("archive extraction" "${CMAKE_COMMAND}" -E chdir "${work_dir}/extracted"
            "${CMAKE_COMMAND}" -E tar xzf "${archive}")
        file(GLOB tree LIST_DIRECTORIES true "${work_dir}/extracted/mddlog-*")
        file(RENAME "${tree}" "${application}/mddlog")
    endif()
endif()

unset(ENV{CMAKE_CXX_COMPILER_LAUNCHER})
run_step("configure" "${CMAKE_COMMAND}" -S "${application}" -B "${work_dir}/build" -G "${GENERATOR}" ${arguments})
run_step("build" "${CMAKE_COMMAND}" --build "${work_dir}/build" ${config_arguments})
file(GLOB_RECURSE programs "${work_dir}/build/application" "${work_dir}/build/your_target"
    "${work_dir}/build/application.exe" "${work_dir}/build/your_target.exe")
list(LENGTH programs program_count)
if(NOT program_count EQUAL 1)
    message(FATAL_ERROR "documented ${PATH_KIND}: expected one program, found '${programs}'")
endif()
run_step("run" "${programs}")
message(STATUS "documented ${PATH_KIND}: configured, built and ran")
