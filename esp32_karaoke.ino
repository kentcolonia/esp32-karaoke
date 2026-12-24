// ESP32 karaoke server. Phones open http://<IP>/  -  the TV or laptop opens http://<IP>/tv
#include <WiFi.h>
#include <WebServer.h>
#include <ESPmDNS.h>
#include <WiFiManager.h>  // Library Manager: "WiFiManager" by tzapu
#include "pages.h"

const char* YT_KEY    = "YOUR_YOUTUBE_API_KEY";

WebServer server(80);

struct Song { uint32_t uid; String id; String title; };
const int MAX_SONGS = 30;
Song q[MAX_SONGS];
int count = 0;
uint32_t nextUid = 1;

void sendPage(const char* body) {
  server.setContentLength(CONTENT_LENGTH_UNKNOWN);
  server.send(200, "text/html", "");
  server.sendContent_P(STYLE);
  server.sendContent_P(body);
  server.sendContent("");
}

String esc(const String& s) {
  String o;
  for (char c : s) {
    if (c == '"' || c == '\\') o += '\\';
    if ((uint8_t)c >= 32) o += c;
  }
  return o;
}

void handleQueue() {
  String j = "[";
  for (int i = 0; i < count; i++) {
    if (i) j += ",";
    j += "{\"uid\":" + String(q[i].uid) + ",\"id\":\"" + q[i].id + "\",\"title\":\"" + esc(q[i].title) + "\"}";
  }
  server.send(200, "application/json", j + "]");
}

bool validId(const String& id) {
  if (id.length() != 11) return false;
  for (char c : id) if (!isalnum((uint8_t)c) && c != '-' && c != '_') return false;
  return true;
}

void handleAdd() {
  String id = server.arg("id"), title = server.arg("title");
  if (!validId(id) || title.length() > 400) { server.send(400, "text/plain", "bad request"); return; }
  if (count >= MAX_SONGS) { server.send(409, "text/plain", "full"); return; }
  q[count++] = { nextUid++, id, title };
  server.send(200, "text/plain", "ok");
}

// Removes by uid, so a double tap never skips two songs
void handleDone() {
  uint32_t uid = server.arg("uid").toInt();
  for (int i = 0; i < count; i++) {
    if (q[i].uid != uid) continue;
    for (int k = i; k < count - 1; k++) q[k] = q[k + 1];
    count--;
    break;
  }
  server.send(200, "text/plain", "ok");
}

void setup() {
  Serial.begin(115200);
  delay(1000);
  WiFi.mode(WIFI_STA);
  pinMode(0, INPUT_PULLUP);  // BOOT button

  WiFiManager wm;
  Serial.println("\nHold BOOT now to forget the saved Wi-Fi");
  delay(3000);
  if (digitalRead(0) == LOW) wm.resetSettings();

  // If the saved Wi-Fi fails, this opens the setup hotspot
  wm.setConfigPortalTimeout(180);
  if (!wm.autoConnect("Karaoke-Setup", "karaoke123")) ESP.restart();
  Serial.print("Open http://");
  Serial.println(WiFi.localIP());
  MDNS.begin("karaoke");

  server.on("/", []() { sendPage(REMOTE); });
  server.on("/tv", []() { sendPage(TV); });
  server.on("/key", []() { server.send(200, "text/plain", YT_KEY); });
  server.on("/q", handleQueue);
  server.on("/add", HTTP_POST, handleAdd);
  server.on("/done", HTTP_POST, handleDone);
  server.begin();
}

void loop() {
  static unsigned long last = 0;
  if (millis() - last > 5000) {
    last = millis();
    Serial.print("Open http://");
    Serial.println(WiFi.localIP());
  }
  server.handleClient();
  delay(2);
}
