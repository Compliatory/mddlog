# Compatibility rule of the installed package (ADR-007). Before 1.0 a minor version may break source
# compatibility, so a request for 0.Y accepts only 0.Y.*; from 1.0 the major version carries that
# promise. One definition, used by the package and by tests/cmake/PackageVersionTest.cmake.
include(CMakePackageConfigHelpers)

function(mddlog_write_package_version file version)
    string(REGEX MATCH "^[0-9]+" major "${version}")
    if(major EQUAL 0)
        set(compatibility SameMinorVersion)
    else()
        set(compatibility SameMajorVersion)
    endif()
    write_basic_package_version_file("${file}" VERSION "${version}" COMPATIBILITY ${compatibility})
endfunction()
