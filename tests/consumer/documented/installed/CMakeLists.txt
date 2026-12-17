# Documented installed-package path, quoted by docs/consumer-requirements.md (#176).
# [example:installed]
cmake_minimum_required(VERSION 4.0.0)
# 1. La porte import std de la série CMake utilisée, AVANT project().
if(CMAKE_VERSION VERSION_GREATER_EQUAL "4.3")
    set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD "451f2fe2-a8a2-47c3-bc32-94786d8fc91b")
else()
    set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD "d0edc3af-4c50-42ea-a356-e2862fe7a444")
endif()
# 2. C++23 sans extensions, AVANT project() : CMake crée la cible du module std à ce moment.
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
project(Application LANGUAGES CXX)
# 3. Les sources du consommateur qui écrivent `import std;`.
set(CMAKE_CXX_MODULE_STD ON)

# [example:find-package]
find_package(mddlog 0.4 CONFIG REQUIRED COMPONENTS core full)
add_executable(application main.cpp)
target_link_libraries(application PRIVATE mddlog::mddlog)
# [/example:find-package]
# [/example:installed]
