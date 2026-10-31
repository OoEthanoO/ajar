// Ajar firmware: reads CO2, temperature and humidity from a Sensirion SCD41
// and publishes them over Bluetooth LE with the standard Environmental Sensing
// Service (see docs/protocol.md), so the Ajar app or any BLE scanner can read
// them.
//
// Board:     ESP32-C6, Arduino core esp32:esp32 3.3.x ("ESP32C6 Dev Module")
// Libraries: NimBLE-Arduino 2.x, Sensirion I2C SCD4x 1.x
//
// If no sensor answers on the I2C bus, the board runs in demo mode and
// publishes simulated readings, so the app can be built before the sensor is
// wired up.

#include <Arduino.h>
#include <NimBLEDevice.h>
#include <SensirionI2cScd4x.h>
#include <Wire.h>
#include <esp_mac.h>

// ---- Configuration ----

// I2C pins. The defaults come from the board definition (GPIO 23 and 22 on the
// ESP32C6 Dev Module). Change them here if your board wires I2C elsewhere.
#ifndef AJAR_SDA
#define AJAR_SDA SDA
#endif
#ifndef AJAR_SCL
#define AJAR_SCL SCL
#endif

// LED colour thresholds in ppm. These are starting points to tune with
// teachers, not health limits.
static const uint16_t kStuffyPpm = 800;
static const uint16_t kOpenWindowPpm = 1200;

// In periodic mode the SCD41 produces a new sample every 5 seconds.
static const uint32_t kSampleIntervalMs = 5000;

// Bluetooth SIG assigned numbers.
static const uint16_t kEnvironmentalSensingService = 0x181A;
static const uint16_t kCo2Concentration = 0x2B8C;  // uint16, ppm
static const uint16_t kTemperature = 0x2A6E;       // sint16, 0.01 degC
static const uint16_t kHumidity = 0x2A6F;          // uint16, 0.01 %

// "Value is not known" markers from the same specification.
static const uint16_t kCo2Unknown = 0xFFFF;
static const int16_t kTemperatureUnknown = INT16_MIN;  // 0x8000
static const uint16_t kHumidityUnknown = 0xFFFF;

// ---- State ----

SensirionI2cScd4x scd4x;
bool demoMode = false;

NimBLECharacteristic* co2Characteristic = nullptr;
NimBLECharacteristic* temperatureCharacteristic = nullptr;
NimBLECharacteristic* humidityCharacteristic = nullptr;

class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* server, NimBLEConnInfo& connInfo) override {
    Serial.printf("Connected to %s\n", connInfo.getAddress().toString().c_str());
  }

  void onDisconnect(NimBLEServer* server, NimBLEConnInfo& connInfo, int reason) override {
    Serial.printf("Disconnected (reason %d), advertising again\n", reason);
  }
};

// ---- Sensor ----

void logSensorError(const char* step, int16_t error) {
  char message[64];
  errorToString(error, message, sizeof message);
  Serial.printf("SCD41 %s failed: %s\n", step, message);
}

// Starts periodic measurement. Returns false if no SCD41 answers.
bool startSensor() {
  Wire.begin(AJAR_SDA, AJAR_SCL);
  scd4x.begin(Wire, SCD41_I2C_ADDR_62);
  delay(30);

  // The sensor keeps measuring across a board reset, so stop it and reload its
  // settings first, as Sensirion's example does.
  scd4x.wakeUp();
  scd4x.stopPeriodicMeasurement();
  scd4x.reinit();

  uint64_t serialNumber = 0;
  int16_t error = scd4x.getSerialNumber(serialNumber);
  if (error != 0) {
    logSensorError("getSerialNumber", error);
    return false;
  }
  Serial.printf("SCD41 serial number: %llu\n", serialNumber);

  error = scd4x.startPeriodicMeasurement();
  if (error != 0) {
    logSensorError("startPeriodicMeasurement", error);
    return false;
  }
  return true;
}

// ---- Status LED ----

// Shows the air quality on the board's RGB LED, if it has one.
void showAirQuality(uint16_t co2Ppm) {
#ifdef RGB_BUILTIN
  const uint8_t level = 16;  // dim enough for a desk
  if (co2Ppm >= kOpenWindowPpm) {
    rgbLedWrite(RGB_BUILTIN, level, 0, 0);
  } else if (co2Ppm >= kStuffyPpm) {
    rgbLedWrite(RGB_BUILTIN, level, level / 2, 0);
  } else {
    rgbLedWrite(RGB_BUILTIN, 0, level, 0);
  }
#endif
}

// ---- Bluetooth ----

// Every unit has its own name, made from the last four hex digits of its
// Bluetooth address, such as "Ajar 3F2A". With a monitor in each classroom,
// the name is how a teacher picks theirs in the app, so write it on the case.
String unitName() {
  uint8_t mac[6] = {0};
  esp_read_mac(mac, ESP_MAC_BT);
  char name[24];
  snprintf(name, sizeof name, "Ajar %02X%02X%s", mac[4], mac[5], demoMode ? " (demo)" : "");
  return String(name);
}

void startBluetooth() {
  const String name = unitName();
  NimBLEDevice::init(name.c_str());

  NimBLEServer* server = NimBLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());
  server->advertiseOnDisconnect(true);

  NimBLEService* service = server->createService(NimBLEUUID(kEnvironmentalSensingService));
  const uint32_t properties = NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY;
  co2Characteristic = service->createCharacteristic(NimBLEUUID(kCo2Concentration), properties);
  temperatureCharacteristic = service->createCharacteristic(NimBLEUUID(kTemperature), properties);
  humidityCharacteristic = service->createCharacteristic(NimBLEUUID(kHumidity), properties);
  co2Characteristic->setValue(kCo2Unknown);
  temperatureCharacteristic->setValue(kTemperatureUnknown);
  humidityCharacteristic->setValue(kHumidityUnknown);

  NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
  advertising->setName(name.c_str());
  advertising->addServiceUUID(service->getUUID());
  advertising->enableScanResponse(true);
  advertising->start();
  Serial.printf("Advertising as \"%s\"\n", name.c_str());
}

// Sets the three characteristics and notifies any connected phone.
void publish(uint16_t co2Ppm, float temperatureC, float humidityPercent) {
  const int16_t temperature = (int16_t)lroundf(temperatureC * 100);
  const uint16_t humidity = (uint16_t)constrain(lroundf(humidityPercent * 100), 0, 10000);

  co2Characteristic->setValue(co2Ppm);
  temperatureCharacteristic->setValue(temperature);
  humidityCharacteristic->setValue(humidity);
  co2Characteristic->notify();
  temperatureCharacteristic->notify();
  humidityCharacteristic->notify();

  showAirQuality(co2Ppm);
  Serial.printf("CO2 %u ppm, %.2f C, %.2f %%RH%s\n", co2Ppm, temperatureC, humidityPercent,
                demoMode ? " (demo)" : "");
}

// ---- Readings ----

void readSensor() {
  bool dataReady = false;
  int16_t error = scd4x.getDataReadyStatus(dataReady);
  if (error != 0) {
    logSensorError("getDataReadyStatus", error);
    return;
  }
  if (!dataReady) {
    return;
  }

  uint16_t co2 = 0;
  float temperature = 0;
  float humidity = 0;
  error = scd4x.readMeasurement(co2, temperature, humidity);
  if (error != 0) {
    logSensorError("readMeasurement", error);
    return;
  }
  if (co2 == 0) {
    return;  // the sensor reports 0 ppm for an invalid sample
  }
  publish(co2, temperature, humidity);
}

// Simulated classroom: CO2 climbs while the room is full, then drops when
// someone opens a window. One cycle takes about three minutes.
void publishDemoReading() {
  static float co2 = 450;
  static bool windowOpen = false;

  co2 += windowOpen ? -60 : random(15, 35);
  if (co2 >= 1400) {
    windowOpen = true;
  }
  if (co2 <= 450) {
    co2 = 450;
    windowOpen = false;
  }
  publish((uint16_t)co2, 21.5f + random(-20, 21) / 100.0f, 40.0f + random(-100, 101) / 100.0f);
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("Ajar starting");

  demoMode = !startSensor();
  if (demoMode) {
    Serial.println("No SCD41 found, so publishing simulated readings (demo mode)");
  }
  startBluetooth();
}

void loop() {
  if (demoMode) {
    delay(kSampleIntervalMs);
    publishDemoReading();
  } else {
    // Polling every second picks up each 5-second sample promptly.
    delay(1000);
    readSensor();
  }
}
