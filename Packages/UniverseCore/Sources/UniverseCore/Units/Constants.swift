import Foundation

/// Physical constants (SI).
public enum Phys {
    public static let G: Double = 6.674_30e-11
    public static let c: Double = 299_792_458
    public static let sigma: Double = 5.670_374_419e-8      // Stefan-Boltzmann
    public static let AU: Double = 149_597_870_700          // m (149,597,870 km)
    public static let lightYear: Double = 9.460_730_472_580_8e15

    public static let earthMass: Double = 5.972_2e24
    public static let earthRadius: Double = 6.371e6
    public static let jupiterMass: Double = 1.898_13e27
    public static let jupiterRadius: Double = 6.991_1e7
    public static let sunMass: Double = 1.988_47e30
    public static let sunRadius: Double = 6.957e8
    public static let sunTemperature: Double = 5_772
    public static let sunLuminosity: Double = 3.828e26

    public static let minute: Double = 60
    public static let hour: Double = 3_600
    public static let day: Double = 86_400
    public static let year: Double = 31_557_600              // Julian year
    public static let gigasecond: Double = 1e9

    /// Schwarzschild radius for a mass in kg.
    public static func schwarzschildRadius(mass: Double) -> Double { 2 * G * mass / (c * c) }

    /// Stefan-Boltzmann luminosity L = 4πR²σT⁴.
    public static func luminosity(radius: Double, temperature: Double) -> Double {
        4 * .pi * radius * radius * sigma * pow(temperature, 4)
    }
}
