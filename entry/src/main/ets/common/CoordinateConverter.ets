export interface GeoCoordinate {
  latitude: number;
  longitude: number;
}

const X_PI: number = Math.PI * 3000 / 180;
const EARTH_RADIUS: number = 6371000;

function isInsideChina(coordinate: GeoCoordinate): boolean {
  return coordinate.longitude >= 72.004 && coordinate.longitude <= 137.8347 &&
    coordinate.latitude >= 0.8293 && coordinate.latitude <= 55.8271;
}

export function bd09ToGcj02(coordinate: GeoCoordinate): GeoCoordinate {
  if (!isInsideChina(coordinate)) {
    return { latitude: coordinate.latitude, longitude: coordinate.longitude };
  }
  const x: number = coordinate.longitude - 0.0065;
  const y: number = coordinate.latitude - 0.006;
  const z: number = Math.sqrt(x * x + y * y) - 0.00002 * Math.sin(y * X_PI);
  const theta: number = Math.atan2(y, x) - 0.000003 * Math.cos(x * X_PI);
  return {
    latitude: z * Math.sin(theta),
    longitude: z * Math.cos(theta)
  };
}

export function gcj02ToBd09(coordinate: GeoCoordinate): GeoCoordinate {
  if (!isInsideChina(coordinate)) {
    return { latitude: coordinate.latitude, longitude: coordinate.longitude };
  }
  const z: number = Math.sqrt(coordinate.longitude * coordinate.longitude + coordinate.latitude * coordinate.latitude) +
    0.00002 * Math.sin(coordinate.latitude * X_PI);
  const theta: number = Math.atan2(coordinate.latitude, coordinate.longitude) +
    0.000003 * Math.cos(coordinate.longitude * X_PI);
  return {
    latitude: z * Math.sin(theta) + 0.006,
    longitude: z * Math.cos(theta) + 0.0065
  };
}

function transformLatitude(x: number, y: number): number {
  let value: number = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * Math.sqrt(Math.abs(x));
  value += (20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0 / 3.0;
  value += (20.0 * Math.sin(y * Math.PI) + 40.0 * Math.sin(y / 3.0 * Math.PI)) * 2.0 / 3.0;
  value += (160.0 * Math.sin(y / 12.0 * Math.PI) + 320 * Math.sin(y * Math.PI / 30.0)) * 2.0 / 3.0;
  return value;
}

function transformLongitude(x: number, y: number): number {
  let value: number = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * Math.sqrt(Math.abs(x));
  value += (20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0 / 3.0;
  value += (20.0 * Math.sin(x * Math.PI) + 40.0 * Math.sin(x / 3.0 * Math.PI)) * 2.0 / 3.0;
  value += (150.0 * Math.sin(x / 12.0 * Math.PI) + 300.0 * Math.sin(x / 30.0 * Math.PI)) * 2.0 / 3.0;
  return value;
}

export function wgs84ToGcj02(coordinate: GeoCoordinate): GeoCoordinate {
  if (!isInsideChina(coordinate)) {
    return { latitude: coordinate.latitude, longitude: coordinate.longitude };
  }
  const semiMajorAxis: number = 6378245.0;
  const eccentricity: number = 0.00669342162296594323;
  let latitudeDelta: number = transformLatitude(coordinate.longitude - 105.0, coordinate.latitude - 35.0);
  let longitudeDelta: number = transformLongitude(coordinate.longitude - 105.0, coordinate.latitude - 35.0);
  const radLatitude: number = coordinate.latitude / 180.0 * Math.PI;
  let magic: number = Math.sin(radLatitude);
  magic = 1 - eccentricity * magic * magic;
  const sqrtMagic: number = Math.sqrt(magic);
  latitudeDelta = (latitudeDelta * 180.0) / ((semiMajorAxis * (1 - eccentricity)) / (magic * sqrtMagic) * Math.PI);
  longitudeDelta = (longitudeDelta * 180.0) / (semiMajorAxis / sqrtMagic * Math.cos(radLatitude) * Math.PI);
  return {
    latitude: coordinate.latitude + latitudeDelta,
    longitude: coordinate.longitude + longitudeDelta
  };
}

export function distanceInMeters(first: GeoCoordinate, second: GeoCoordinate): number {
  const firstLatitude: number = first.latitude * Math.PI / 180;
  const secondLatitude: number = second.latitude * Math.PI / 180;
  const latitudeDelta: number = secondLatitude - firstLatitude;
  const longitudeDelta: number = (second.longitude - first.longitude) * Math.PI / 180;
  const value: number = Math.sin(latitudeDelta / 2) * Math.sin(latitudeDelta / 2) +
    Math.cos(firstLatitude) * Math.cos(secondLatitude) *
    Math.sin(longitudeDelta / 2) * Math.sin(longitudeDelta / 2);
  return 2 * EARTH_RADIUS * Math.atan2(Math.sqrt(value), Math.sqrt(1 - value));
}
