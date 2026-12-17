# Negative controls of the frozen consumer (#173): a new pure virtual member of an extension
# interface and a changed signature, injected into a copy of the sources, must stop its build.
foreach(required_var SOURCE_DIR WORK_DIR CXX_COMPILER GENERATOR)
    if(NOT DEFINED ${required_var})
        message(FATAL_ERROR "PreviousReleaseNegativeControls.cmake: ${required_var} must be set with -D")
    endif()
endforeach()

file(REMOVE_RECURSE "${WORK_DIR}")
set(tree "${WORK_DIR}/tree")
file(COPY "${SOURCE_DIR}/CMakeLists.txt" "${SOURCE_DIR}/cmake" "${SOURCE_DIR}/include"
    "${SOURCE_DIR}/tools" DESTINATION "${tree}")

function(mutate file anchor replacement)
    file(READ "${tree}/${file}" content)
    string(FIND "${content}" "${anchor}" at)
    if(at EQUAL -1)
        message(FATAL_ERROR "negative control drift: '${anchor}' is no longer in ${file}")
    endif()
    string(REPLACE "${anchor}" "${replacement}" content "${content}")
    file(WRITE "${tree}/${file}" "${content}")
endfunction()

# 1. A pure virtual member an integrator does not implement; mddlog's own sinks implement it.
mutate(include/mddlog/sinks/AuditSink.cppm
    "virtual bool accept(const core::AuditEvent& event) = 0;"
    "virtual bool accept(const core::AuditEvent& event) = 0;\n    virtual void negativeControl() = 0;")
mutate(include/mddlog/adapter/AuditStore.cppm
    "[[nodiscard]] bool accept(const core::AuditEvent& event) override {"
    "void negativeControl() override {}\n    [[nodiscard]] bool accept(const core::AuditEvent& event) override {")
# 2. A defaulted parameter: every call still compiles, the operation's type does not.
mutate(include/mddlog/adapter/AuditService.cppm
    "[[nodiscard]] AuditDrainResult poll() {"
    "[[nodiscard]] AuditDrainResult poll(int negativeControl = 0) {\n        (void)negativeControl;")

set(arguments)
foreach(forwarded IN ITEMS CMAKE_AR CMAKE_RANLIB CMAKE_CXX_STDLIB_MODULES_JSON CMAKE_OSX_SYSROOT
        CMAKE_CXX_FLAGS CMAKE_BUILD_TYPE)
    if(DEFINED ${forwarded} AND NOT "${${forwarded}}" STREQUAL "")
        list(APPEND arguments "-D${forwarded}=${${forwarded}}")
    endif()
endforeach()
unset(ENV{CMAKE_CXX_COMPILER_LAUNCHER})
execute_process(COMMAND "${CMAKE_COMMAND}"
    -S "${SOURCE_DIR}/tests/consumer/previous-release/tests/consumer/package" -B "${WORK_DIR}/build"
    -G "${GENERATOR}" "-DCMAKE_CXX_COMPILER=${CXX_COMPILER}" ${arguments}
    -DMDDLOG_CONSUMER_MODE=source "-DMDDLOG_SOURCE_DIR=${tree}" -DENABLE_CACHE=OFF
    "-DMDDLOG_CONSUMER_EXPECTED_VERSION=${EXPECTED_VERSION}"
    RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT result EQUAL 0)
    message(FATAL_ERROR "the mutated sources must still configure:\n${output}\n${error}")
endif()

# Keep going after the first failure, so that each control is observed in one build.
set(keep_going -k 0)
if(NOT GENERATOR MATCHES "Ninja")
    message(FATAL_ERROR "The negative controls need a Ninja generator.")
endif()
execute_process(COMMAND "${CMAKE_COMMAND}" --build "${WORK_DIR}/build"
    --target consumer_extensions consumer_signatures -- ${keep_going}
    RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(result EQUAL 0)
    message(FATAL_ERROR "the frozen consumer still builds against an incompatible candidate")
endif()
foreach(expected IN ITEMS HostExtensions.cpp SignaturePins.cpp)
    if(NOT "${output}${error}" MATCHES "${expected}[^\n]*(error|C[0-9][0-9][0-9][0-9])")
        message(FATAL_ERROR "no diagnostic from ${expected}:\n${output}\n${error}")
    endif()
endforeach()
message(STATUS "frozen consumer: both incompatible changes are refused")
