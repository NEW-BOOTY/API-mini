#!/bin/bash
javac -d ../../bin/java-classes mimics/*.java MimicLauncher.java
jar cfe ../../bin/java-mimics.jar MimicLauncher -C ../../bin/java-classes .
