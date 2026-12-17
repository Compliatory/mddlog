# Documented FetchContent path, quoted by docs/consumer-requirements.md (#176).
# [example:fetchcontent]
cmake_minimum_required(VERSION 4.0.0)
# Identifiant propre à la série de CMake : celui-ci vaut pour 4.3.
set(CMAKE_EXPERIMENTAL_CXX_IMPORT_STD "451f2fe2-a8a2-47c3-bc32-94786d8fc91b") # 4.0-4.2 : "d0edc3af-4c50-42ea-a356-e2862fe7a444"
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_EXTENSIONS OFF)
project(application LANGUAGES CXX)

include(FetchContent)
# MDDLOG_ARCHIVE : chemin ou URL d'une archive source ; ajoutez URL_HASH pour un téléchargement.
FetchContent_Declare(mddlog URL "${MDDLOG_ARCHIVE}")
FetchContent_MakeAvailable(mddlog)
add_executable(your_target main.cpp)
target_link_libraries(your_target PRIVATE mddlog::mddlog)
set_target_properties(your_target PROPERTIES CXX_MODULE_STD ON) # si vos sources font `import std`
# [/example:fetchcontent]
