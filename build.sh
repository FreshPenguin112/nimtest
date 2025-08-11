#!/bin/env bash

nim c -d:release neofetch.nim
nim c -d:mingw -d:release neofetch.nim
echo done