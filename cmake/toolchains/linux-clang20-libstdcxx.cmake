# Clang's admitted floor with GCC 16.1's libstdc++, exercised by clang-build.yml (#151).
if(NOT CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    message(FATAL_ERROR "The linux-clang20-libstdcxx toolchain is only valid on Linux hosts.")
endif()

set(_mddlog_llvm_root "$ENV{MDDLOG_LLVM_ROOT}")
if(NOT _mddlog_llvm_root)
    set(_mddlog_llvm_root "/usr/lib/llvm-20")
endif()
set(_mddlog_gcc_root "$ENV{MDDLOG_GCC_ROOT}")
if(NOT _mddlog_gcc_root)
    # The gcc:16.1.0 container installs its compiler and standard library here.
    set(_mddlog_gcc_root "/usr/local")
endif()

set(CMAKE_CXX_COMPILER "${_mddlog_llvm_root}/bin/clang++" CACHE FILEPATH "" FORCE)
set(CMAKE_AR "${_mddlog_llvm_root}/bin/llvm-ar" CACHE FILEPATH "" FORCE)
set(CMAKE_RANLIB "${_mddlog_llvm_root}/bin/llvm-ranlib" CACHE FILEPATH "" FORCE)
set(CMAKE_CXX_FLAGS_INIT "--gcc-toolchain=${_mddlog_gcc_root} -stdlib=libstdc++")

# Clang need not discover a separately installed GCC's module manifest on its own.
execute_process(
    COMMAND "${_mddlog_gcc_root}/bin/g++" -print-file-name=libstdc++.modules.json
    RESULT_VARIABLE _mddlog_manifest_result
    OUTPUT_VARIABLE _mddlog_manifest
    OUTPUT_STRIP_TRAILING_WHITESPACE
)
if(NOT _mddlog_manifest_result EQUAL 0 OR NOT EXISTS "${_mddlog_manifest}")
    message(FATAL_ERROR "No libstdc++.modules.json from GCC under '${_mddlog_gcc_root}'.")
endif()
set(CMAKE_CXX_STDLIB_MODULES_JSON "${_mddlog_manifest}" CACHE FILEPATH "" FORCE)

foreach(_mddlog_required_tool
        "${CMAKE_CXX_COMPILER}"
        "${CMAKE_AR}"
        "${CMAKE_RANLIB}")
    if(NOT EXISTS "${_mddlog_required_tool}")
        message(FATAL_ERROR "Required Clang 20 tool is missing: ${_mddlog_required_tool}")
    endif()
endforeach()
