#!/bin/bash

temp=$(dirname "$(realpath ${BASH_SOURCE[0]})")

export REPO_ROOT="$temp"
