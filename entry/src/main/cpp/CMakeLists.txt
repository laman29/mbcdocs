cmake_minimum_required(VERSION 3.4.1)
project(mbcdsp)
set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})
if(DEFINED PACKAGE_FIND_FILE)
    include(${PACKAGE_FIND_FILE})
endif()
include_directories(${NATIVERENDER_ROOT_PATH})
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ENABLE_SDL OFF CACHE BOOL "" FORCE)
set(ENABLE_DECODER OFF CACHE BOOL "" FORCE)
set(ENABLE_ENCODER OFF CACHE BOOL "" FORCE)
set(ENABLE_SHERLOCK265 OFF CACHE BOOL "" FORCE)
set(ENABLE_INTERNAL_DEVELOPMENT_TOOLS OFF CACHE BOOL "" FORCE)
set(WITH_FUZZERS OFF CACHE BOOL "" FORCE)
add_subdirectory(third_party/libde265-1.1.3 EXCLUDE_FROM_ALL)
include_directories(third_party/libde265-1.1.3 ${CMAKE_CURRENT_BINARY_DIR}/third_party/libde265-1.1.3)
add_library(mbcdsp SHARED napi_init.cpp)
target_link_libraries(mbcdsp PUBLIC
    libace_napi.z.so
    libnative_media_avsource.so
    libnative_media_avdemuxer.so
    libnative_media_acodec.so
    libnative_media_codecbase.so
    libnative_media_core.so
    libnative_window.so
    de265
)
