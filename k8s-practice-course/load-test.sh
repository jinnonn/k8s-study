#!/bin/bash

IP_OF_NODE=162.19.116.93

for i in {1..1000000}; do
    curl http://$IP_OF_NODE:32080/ > /dev/null 2>&1
done