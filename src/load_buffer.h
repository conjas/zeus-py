#include <raylib.h>
#include "cgltf.h"
#include <raymath.h> // Required for: Vector3, Quaternion and Matrix functionality
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h> // Required for: malloc(), calloc(), free()
#include <string.h> // Required for: memcmp(), strlen(), strncpy()

Model LoadGLTF_buffer(uint8_t *fileData, uint64_t dataSize);
