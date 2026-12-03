/*
 * Nanit Ground Drone — module 4
 * -----------------------------
 * MPU6050 attitude (roll / pitch / yaw) + MG90S servo follows X (roll) angle.
 * Serial telemetry for Qt-QML flight-instrument UI.
 *
 * Wiring:
 *   MPU6050 SCL -> P9_1  (Mega 21 — hardware I2C SCL)
 *   MPU6050 SDA -> P9_2  (Mega 20 — hardware I2C SDA)
 *   MPU6050 VCC -> 5V / 3.3V (match module)
 *   MPU6050 GND -> GND
 *   MG90S signal -> P4_2 (Mega 44 — hardware PWM)
 *   MG90S V+ / GND -> external 5V supply (common GND with Nanit)
 *
 * Telemetry (9600):
 *   TEL:OK:1,ROLL:..,PITCH:..,YAW:..,AX:..,AY:..,AZ:..,GX:..,GY:..,GZ:..,TEMP:..,SERVO:..,MODE:AUTO
 *
 * Commands:
 *   CMD:MODE:AUTO|MANUAL
 *   CMD:SERVO:0-180
 *   CMD:CALIB
 */

#include <NanitLib.h>
#include <Wire.h>
#include <Servo.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <math.h>

// ---------- pins ----------
// P9_1 / P9_2 are hardware I2C — Wire.begin() uses them automatically.
const uint8_t PIN_SERVO = P4_2;  // Mega 44

// ---------- tunables ----------
const unsigned long SAMPLE_MS = 20;   // ~50 Hz IMU + servo
const unsigned long SERIAL_MS = 50;   // 20 Hz telemetry
const float COMP_ALPHA = 0.96f;       // complementary filter (gyro weight)
const float ROLL_LIMIT_DEG = 90.0f;   // map ±90° → 0..180 servo

// ---------- state ----------
Adafruit_MPU6050 mpu;
Servo servoMotor;

enum Mode : uint8_t { MODE_AUTO = 0, MODE_MANUAL = 1 };
Mode mode = MODE_AUTO;

bool imuOk = false;
float rollDeg = 0.0f;    // X angle (bank)
float pitchDeg = 0.0f;   // Y angle
float yawDeg = 0.0f;     // integrated gyro Z (drifts)

float axG = 0.0f, ayG = 0.0f, azG = 0.0f;
float gxDps = 0.0f, gyDps = 0.0f, gzDps = 0.0f;
float tempC = 0.0f;

float gyroBiasX = 0.0f;
float gyroBiasY = 0.0f;
float gyroBiasZ = 0.0f;

int servoAngle = 90;
int manualServo = 90;

unsigned long lastSampleMs = 0;
unsigned long lastSerialMs = 0;
unsigned long lastImuMs = 0;

String serialLine;

// ---------- helpers ----------
const char *modeName(Mode m) {
  return m == MODE_MANUAL ? "MANUAL" : "AUTO";
}

float rad2deg(float r) {
  return r * 57.2957795f;
}

float clampf(float v, float lo, float hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

int rollToServo(float roll) {
  // +roll (right wing down) → servo > 90; -roll → servo < 90
  const float limited = clampf(roll, -ROLL_LIMIT_DEG, ROLL_LIMIT_DEG);
  const int angle = (int)lroundf(90.0f + limited);
  return constrain(angle, 0, 180);
}

void applyServo(int angle) {
  angle = constrain(angle, 0, 180);
  if (angle == servoAngle) {
    return;
  }
  servoAngle = angle;
  servoMotor.write(servoAngle);
}

bool calibrateGyro(uint16_t samples = 200) {
  sensors_event_t a, g, temp;
  double sumX = 0, sumY = 0, sumZ = 0;
  uint16_t ok = 0;

  for (uint16_t i = 0; i < samples; i++) {
    if (!mpu.getEvent(&a, &g, &temp)) {
      delay(5);
      continue;
    }
    sumX += rad2deg(g.gyro.x);
    sumY += rad2deg(g.gyro.y);
    sumZ += rad2deg(g.gyro.z);
    ok++;
    delay(5);
  }

  if (ok < samples / 2) {
    return false;
  }

  gyroBiasX = (float)(sumX / ok);
  gyroBiasY = (float)(sumY / ok);
  gyroBiasZ = (float)(sumZ / ok);
  return true;
}

bool initImu() {
  Wire.begin();  // Mega: SDA=20 (P9_2), SCL=21 (P9_1)

  if (!mpu.begin(0x68, &Wire)) {
    // some modules use 0x69 when AD0 is HIGH
    if (!mpu.begin(0x69, &Wire)) {
      return false;
    }
  }

  mpu.setAccelerometerRange(MPU6050_RANGE_4_G);
  mpu.setGyroRange(MPU6050_RANGE_500_DEG);
  mpu.setFilterBandwidth(MPU6050_BAND_21_HZ);
  delay(50);

  // Seed attitude from accelerometer so UI starts near level.
  sensors_event_t a, g, temp;
  if (mpu.getEvent(&a, &g, &temp)) {
    rollDeg = rad2deg(atan2f(a.acceleration.y, a.acceleration.z));
    pitchDeg = rad2deg(atan2f(-a.acceleration.x,
                              sqrtf(a.acceleration.y * a.acceleration.y +
                                    a.acceleration.z * a.acceleration.z)));
    yawDeg = 0.0f;
  }

  calibrateGyro();
  return true;
}

void updateImu(float dt) {
  sensors_event_t a, g, temp;
  if (!mpu.getEvent(&a, &g, &temp)) {
    imuOk = false;
    return;
  }
  imuOk = true;

  // m/s^2 → g for telemetry readability
  axG = a.acceleration.x / 9.80665f;
  ayG = a.acceleration.y / 9.80665f;
  azG = a.acceleration.z / 9.80665f;

  gxDps = rad2deg(g.gyro.x) - gyroBiasX;
  gyDps = rad2deg(g.gyro.y) - gyroBiasY;
  gzDps = rad2deg(g.gyro.z) - gyroBiasZ;
  tempC = temp.temperature;

  const float accelRoll = rad2deg(atan2f(a.acceleration.y, a.acceleration.z));
  const float accelPitch = rad2deg(atan2f(
      -a.acceleration.x,
      sqrtf(a.acceleration.y * a.acceleration.y + a.acceleration.z * a.acceleration.z)));

  rollDeg = COMP_ALPHA * (rollDeg + gxDps * dt) + (1.0f - COMP_ALPHA) * accelRoll;
  pitchDeg = COMP_ALPHA * (pitchDeg + gyDps * dt) + (1.0f - COMP_ALPHA) * accelPitch;
  yawDeg += gzDps * dt;
  if (yawDeg > 180.0f) yawDeg -= 360.0f;
  if (yawDeg < -180.0f) yawDeg += 360.0f;
}

void parseCommand(String line) {
  line.trim();
  line.toUpperCase();
  if (!line.startsWith(F("CMD:"))) {
    return;
  }

  const int p1 = line.indexOf(':');
  const int p2 = line.indexOf(':', p1 + 1);
  if (p1 < 0 || p2 < 0) {
    return;
  }

  const String key = line.substring(p1 + 1, p2);
  const String val = line.substring(p2 + 1);

  if (key == F("MODE")) {
    if (val == F("MANUAL")) {
      mode = MODE_MANUAL;
      applyServo(manualServo);
    } else if (val == F("AUTO")) {
      mode = MODE_AUTO;
    }
  } else if (key == F("SERVO")) {
    manualServo = constrain(val.toInt(), 0, 180);
    if (mode == MODE_MANUAL) {
      applyServo(manualServo);
    }
  } else if (key == F("CALIB")) {
    calibrateGyro();
    yawDeg = 0.0f;
  }
}

void emitTelemetry() {
  Serial.print(F("TEL:OK:"));
  Serial.print(imuOk ? 1 : 0);
  Serial.print(F(",MODE:"));
  Serial.print(modeName(mode));
  Serial.print(F(",ROLL:"));
  Serial.print(rollDeg, 2);
  Serial.print(F(",PITCH:"));
  Serial.print(pitchDeg, 2);
  Serial.print(F(",YAW:"));
  Serial.print(yawDeg, 2);
  Serial.print(F(",AX:"));
  Serial.print(axG, 3);
  Serial.print(F(",AY:"));
  Serial.print(ayG, 3);
  Serial.print(F(",AZ:"));
  Serial.print(azG, 3);
  Serial.print(F(",GX:"));
  Serial.print(gxDps, 2);
  Serial.print(F(",GY:"));
  Serial.print(gyDps, 2);
  Serial.print(F(",GZ:"));
  Serial.print(gzDps, 2);
  Serial.print(F(",TEMP:"));
  Serial.print(tempC, 1);
  Serial.print(F(",SERVO:"));
  Serial.println(servoAngle);
}

void setup() {
  Nanit_Base_Start();

  servoMotor.attach(PIN_SERVO);
  servoMotor.write(90);
  servoAngle = 90;
  manualServo = 90;

  Serial.begin(NANIT_SERIAL_SPEED);
  Serial.println(F("Nanit ground drone module4 ready (MPU6050 + MG90S)"));
  Serial.println(F("MPU6050 I2C SCL=P9_1 SDA=P9_2  Servo=P4_2"));
  Serial.println(F("CMD:MODE:AUTO|MANUAL  CMD:SERVO:0-180  CMD:CALIB"));

  imuOk = initImu();
  if (imuOk) {
    Serial.println(F("IMU OK — keep board still during gyro bias calib"));
  } else {
    Serial.println(F("IMU FAIL — check wiring / address 0x68|0x69"));
  }

  lastImuMs = millis();
  applyServo(90);

  // Show brief status on Nanit TFT
  tft.fillScreen(ST7735_BLACK);
  tft.setTextColor(ST7735_WHITE);
  tft.setTextSize(1);
  tft.setCursor(8, 12);
  tft.print(F("Module 4 Attitude"));
  tft.setCursor(8, 32);
  tft.print(imuOk ? F("IMU: OK") : F("IMU: FAIL"));
  tft.setCursor(8, 48);
  tft.print(F("Servo -> ROLL(X)"));
}

void loop() {
  const unsigned long now = millis();

  // ---- serial commands ----
  while (Serial.available() > 0) {
    const char c = (char)Serial.read();
    if (c == '\n' || c == '\r') {
      if (serialLine.length() > 0) {
        parseCommand(serialLine);
        serialLine = "";
      }
    } else if (serialLine.length() < 64) {
      serialLine += c;
    } else {
      serialLine = "";
    }
  }

  // ---- IMU + servo ----
  if (now - lastSampleMs >= SAMPLE_MS) {
    lastSampleMs = now;
    float dt = (now - lastImuMs) / 1000.0f;
    lastImuMs = now;
    if (dt <= 0.0f || dt > 0.25f) {
      dt = SAMPLE_MS / 1000.0f;
    }

    updateImu(dt);

    if (mode == MODE_AUTO && imuOk) {
      applyServo(rollToServo(rollDeg));
    } else if (mode == MODE_MANUAL) {
      applyServo(manualServo);
    }
  }

  // ---- telemetry ----
  if (now - lastSerialMs >= SERIAL_MS) {
    lastSerialMs = now;
    emitTelemetry();
  }
}
