#!/bin/bash
echo "Building Chimera polyglot project..."
make -C src/c
cd src/js && npm install && cd ../..
cd src/java && ./build.sh && cd ../..
echo "All components built."
