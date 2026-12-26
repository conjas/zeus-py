#ifndef VIEW_H
#define VIEW_H

// #include <cstdint>
// #include <math.h>
#include <raylib.h>
// #include <raymath.h>
#include <stdint.h>
// #include <stdio.h>
#include <stdlib.h>
// #include <string.h>

#define WINDOW_WIDTH 800
#define WINDOW_HEIGHT 600

// Camera control settings
#define CAMERA_MOUSE_SENSITIVITY 0.003f
#define CAMERA_ZOOM_SPEED 0.1f
#define CAMERA_MIN_DISTANCE 1.0f
#define CAMERA_MAX_DISTANCE 100.0f

// Isometric camera settings
#define ISO_CAMERA_ANGLE 45.0f // Angle in degrees
#define ISO_CAMERA_PAN_SPEED 10.0f
#define ISO_CAMERA_EDGE_SCROLL_ZONE 20 // Pixels from edge
#define ISO_CAMERA_EDGE_SCROLL_SPEED 8.0f
#define ISO_CAMERA_MIN_HEIGHT 5.0f
#define ISO_CAMERA_MAX_HEIGHT 50.0f
#define ISO_CAMERA_ZOOM_SPEED 2.0f
#define ISO_CAMERA_SMOOTHING 0.15f // Smooth camera movement

// Unit settings
#define MAX_UNITS 100
#define UNIT_SIZE 0.3f
#define UNIT_SPEED 2.0f
#define UNIT_TURN_SPEED 3.0f
#define UNIT_DETECTION_RANGE 5.0f
#define UNIT_AVOIDANCE_DISTANCE 1.5f
#define UNIT_WANDER_RADIUS 10.0f
#define UNIT_HEIGHT_OFFSET 0.2f
#define UNIT_ARRIVAL_DISTANCE 0.5f

// Camera view modes
typedef enum { VIEW_MODE_ORBIT, VIEW_MODE_ISOMETRIC } ViewMode;

// Structure to hold camera orbit data
typedef struct {
  float distance;
  float rotationH; // Horizontal rotation (around Y axis)
  float rotationV; // Vertical rotation (pitch)
  Vector3 target;
} OrbitCamera;

// Structure to hold isometric camera data
typedef struct {
  Vector3 position;
  Vector3 target;
  float height;
  float angle;            // Fixed angle for isometric view
  Vector3 targetPosition; // For smooth movement
  Vector3 targetTarget;   // For smooth panning
  // Selection box
  bool selecting;
  Vector2 selectionStart;
  Vector2 selectionEnd;
} IsometricCamera;

// Structure for units
typedef struct {
  Vector3 position;
  Vector3 velocity;
  Vector3 targetPosition;
  Vector3 commandTarget; // Target set by player command
  bool hasCommand;       // Whether unit has a player command
  float rotation;
  float moveTimer;
  float size;
  Color color;
  bool active;
  bool selected;
  int groupId; // Control group ID (0 = no group, 1-9 = groups)
} Unit;

// Command marker structure
typedef struct {
  Vector3 position;
  float timer;
  bool active;
} CommandMarker;

// Control group structure
typedef struct {
  int unitIndices[MAX_UNITS];
  int unitCount;
  bool active;
} ControlGroup;

typedef struct {
  ViewMode viewMode;
  OrbitCamera orbit;
  IsometricCamera isometric;
  Camera3D camera;
  Model model;
  Vector3 modelCenter;
  Vector3 modelSize;
  RenderTexture2D target;
  float maxDimension;
  bool showInfo;
  bool showGrid;
  bool showAxes;
  bool showUnits;
  int totalTriangles;
  int totalVertices;
} Info;

// int show(Info *info, int sizex, int sizey, int height);
int show(Info *info, int x, int y, int w, int h);
int init(Info *info, uint8_t *bytes, uint64_t len);
void init_data(Info *info, uint8_t *bytes, uint64_t len); 
void refresh_info(Info *info, int x, int y);
void keys(Info *info);

BoundingBox GetModelBounds(Model model);

#endif
