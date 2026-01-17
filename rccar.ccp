#include <Servo.h>
#include <SoftwareSerial.h>

// --- Pin Definitions ---
// Bluetooth
SoftwareSerial BT(10, 11); // RX, TX

// Motors (L298N)
const int IN1 = 2;
const int IN2 = 3;
const int IN3 = 4;
const int IN4 = 5;
const int ENA = 6;
const int ENB = 7;

// Servo & Sensor
Servo myServo;
const int servoPin = 9;
const int trigPin = A0;
const int echoPin = A1;

// LEDs & Buzzer
const int ledLeft = A2;
const int ledRight = A3;
const int ledObstacle = A4;
const int ledPower = A5;
const int buzzer = 8;

// --- Variables ---
char command; 
long duration;
int distance;
int safetyDistance = 20; // Distance in cm to trigger avoidance

// Timer for Power LED Blinking (Non-blocking)
unsigned long previousMillis = 0;
const long interval = 500; // Blink every 500ms
int powerLedState = LOW;

void setup() {
  // Setup Pins
  pinMode(IN1, OUTPUT); pinMode(IN2, OUTPUT);
  pinMode(IN3, OUTPUT); pinMode(IN4, OUTPUT);
  pinMode(ENA, OUTPUT); pinMode(ENB, OUTPUT);
  
  pinMode(trigPin, OUTPUT); pinMode(echoPin, INPUT);
  
  pinMode(ledLeft, OUTPUT); pinMode(ledRight, OUTPUT);
  pinMode(ledObstacle, OUTPUT); pinMode(ledPower, OUTPUT);
  pinMode(buzzer, OUTPUT);

  // Initialize Servo
  myServo.attach(servoPin);
  myServo.write(90); // Look straight

  // Initialize Serial
  Serial.begin(9600);
  BT.begin(9600); 
  
  // Set Motor Speed (0-255)
  analogWrite(ENA, 200); 
  analogWrite(ENB, 200);
}

void loop() {
  // 1. Handle Power LED Blinking (Multitasking)
  unsigned long currentMillis = millis();
  if (currentMillis - previousMillis >= interval) {
    previousMillis = currentMillis;
    powerLedState = (powerLedState == LOW) ? HIGH : LOW;
    digitalWrite(ledPower, powerLedState);
  }

  // 2. Measure Distance
  distance = getDistance();

  // 3. Obstacle Logic
  if (distance <= safetyDistance) {
    // OBSTACLE DETECTED!
    digitalWrite(ledObstacle, HIGH); // Turn on Warning LED
    stopCar();
    avoidObstacle();
    digitalWrite(ledObstacle, LOW);  // Turn off Warning LED
  } 
  else {
    // 4. Bluetooth Control (Manual Mode)
    if (BT.available()) {
      command = BT.read();
      executeCommand(command);
    }
  }
}

// --- Helper Functions ---

void executeCommand(char cmd) {
  switch (cmd) {
    case 'F': moveForward(); break;
    case 'B': moveBackward(); break;
    case 'L': turnLeft(); break;
    case 'R': turnRight(); break;
    case 'S': stopCar(); break;
  }
}

void avoidObstacle() {
  // 1. Stop and Beep
  stopCar();
  tone(buzzer, 1000); // Beep
  delay(200);
  noTone(buzzer);
  
  // 2. Look Right (0 degrees)
  myServo.write(0);
  delay(500);
  int rightDist = getDistance();
  
  // 3. Look Left (180 degrees)
  myServo.write(180);
  delay(500);
  int leftDist = getDistance();
  
  // 4. Return to Center
  myServo.write(90);
  delay(500);
  
  // 5. Decide which way to turn
  if (rightDist > leftDist) {
    turnRight();
    delay(500); // Turn for a bit
    stopCar();
  } else {
    turnLeft();
    delay(500); // Turn for a bit
    stopCar();
  }
}

void moveForward() {
  digitalWrite(IN1, HIGH); digitalWrite(IN2, LOW);
  digitalWrite(IN3, HIGH); digitalWrite(IN4, LOW);
  resetLeds();
}

void moveBackward() {
  digitalWrite(IN1, LOW); digitalWrite(IN2, HIGH);
  digitalWrite(IN3, LOW); digitalWrite(IN4, HIGH);
  resetLeds();
}

void turnLeft() {
  // Turn ON Left LED
  digitalWrite(ledLeft, HIGH); digitalWrite(ledRight, LOW);
  
  // Beep once
  tone(buzzer, 2000, 100); 

  digitalWrite(IN1, LOW); digitalWrite(IN2, HIGH); // Left Motor Back
  digitalWrite(IN3, HIGH); digitalWrite(IN4, LOW); // Right Motor Fwd
}

void turnRight() {
  // Turn ON Right LED
  digitalWrite(ledLeft, LOW); digitalWrite(ledRight, HIGH);
  
  // Beep once
  tone(buzzer, 2000, 100);

  digitalWrite(IN1, HIGH); digitalWrite(IN2, LOW); // Left Motor Fwd
  digitalWrite(IN3, LOW); digitalWrite(IN4, HIGH); // Right Motor Back
}

void stopCar() {
  digitalWrite(IN1, LOW); digitalWrite(IN2, LOW);
  digitalWrite(IN3, LOW); digitalWrite(IN4, LOW);
  resetLeds();
}

void resetLeds() {
  digitalWrite(ledLeft, LOW);
  digitalWrite(ledRight, LOW);
}

int getDistance() {
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);
  
  duration = pulseIn(echoPin, HIGH);
  int cm = duration * 0.034 / 2;
  
  if (cm == 0) return 200; // Filter 0 readings
  return cm;
}
