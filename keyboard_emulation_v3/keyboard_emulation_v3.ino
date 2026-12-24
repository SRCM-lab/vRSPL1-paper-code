uint8_t buf[8] = {
  0  
};                                // The instead of 7 variables, but1, buf2 and so on. 

#define PIN_PgUp A0

//define SERIAL_DEBUG

bool currState_PgUp = HIGH;
bool prevState_PgUp = HIGH;

unsigned long prevTime_PgUp = 0;   // unsigned long: extended size variables for number storage, and store 32 bits
unsigned long waitTime_PgUp = 50;

void setup()
{
  Serial.begin(9600);              // begin serial communications @ 9600 bits/sec
  pinMode(PIN_PgUp, INPUT_PULLUP); // initialize pin A0 as an input with the internal pull-up resister enabled (i.e., when the button is not pressed, the internal pull-up resister connected to 5V)
  pinMode(12, OUTPUT);
  pinMode(13, OUTPUT);
  delay(200);
}

void loop() 
{
  checkButton();
}

void checkButton() {

//First thing need to be done is to establish a variable to hold their info coming in from the switch.
//The info coming from the switch will be either a "1" or "0". 
//Call the variable "currRead_PgUp" and set it to equal whatever being read on A0, using digitalRead(PIN_PgUp)

  bool currRead_PgUp = digitalRead(PIN_PgUp); //a bool holds one of two values, true or false 

  if (currRead_PgUp != prevState_PgUp) {      // "!=" compares the variable on the left with the values on the right of the operator. Returns "True" when the two are not equal. 
    prevTime_PgUp = millis();                 //millis: returns number of msec passed since the Arduino board began running the current program.
  }

  if ((millis() - prevTime_PgUp) > waitTime_PgUp) {
    if (currRead_PgUp != currState_PgUp) {
      currState_PgUp = currRead_PgUp;

      if (currState_PgUp == LOW) {            // if the currState is low, send the code      
        buf[2] = 62;                          // Assign the value 62 to the 3rd field in the array. HID: 62 = F5 (ref: USB HID usage table. 75th line from the top of "Keyboard" list)
        digitalWrite(12, HIGH);      
        digitalWrite(13, HIGH);
        Serial.write(buf, 8);                 // Send keypress     
        releaseKey();                         // Release the keyboard
        delay(1000);                          // in msec
        digitalWrite(12, LOW);
        digitalWrite(13, LOW);
      }
    }
  }
  prevState_PgUp = currRead_PgUp;
}

void releaseKey() 
{
  buf[0] = 0;
  buf[2] = 0;
  Serial.write(buf, 8);                        // Release key  
}
