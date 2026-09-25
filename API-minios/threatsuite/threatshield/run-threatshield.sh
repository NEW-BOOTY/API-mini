#!/bin/bash
java -jar target/threatshield-1.0.0-shaded.jar "$(cat "$1")"
