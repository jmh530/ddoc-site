/// Convert temperatures between scales.
module temperature;

/**
Convert a Celsius reading to Fahrenheit.

Params:
    celsius = Temperature in degrees Celsius.
Returns:
    Temperature in degrees Fahrenheit as a double. Zero Celsius maps to 32 °F.
*/
double fahrenheit(double celsius)
{
    return celsius * 1.8 + 32;
}

///
unittest
{
    assert(fahrenheit(20.0) == 68.0);
}

/**
Convert a single-precision Celsius reading to Fahrenheit.

Params:
    celsius = Temperature in degrees Celsius.
Returns:
    Temperature in degrees Fahrenheit as a float. Zero Celsius maps to 32 °F.
*/
float fahrenheit(float celsius)
{
    return celsius * 1.8f + 32;
}

///
unittest
{
    assert(fahrenheit(0.0f) == 32.0f);
}
