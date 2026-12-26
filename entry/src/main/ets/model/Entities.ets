export interface Account {
  username: string;
  displayName: string;
  puid: number;
  fid: number;
  schoolName: string;
  avatarUrl: string;
  clientId: string;
  imEncryptedPassword: string;
  uid: string;
  schoolUnits?: SchoolUnit[];
}

export interface SchoolUnit {
  fid: number;
  schoolName: string;
}

export interface ClientConfiguration {
  fid: number;
  appProfileId: string;
  customUserAgent: string;
  customPackageName: string;
}

export interface FacePhoto {
  objectId: string;
  useCount: number;
  isFailureBefore: boolean;
}

export interface OtherUser {
  phoneNumber: string;
  encryptedPassword: string;
  displayName: string;
  puid: number;
  fid: number;
  schoolName: string;
  avatarUrl: string;
  clientId: string;
  imEncryptedPassword: string;
  uid: string;
  deviceCode: string;
  uniqueId: string;
  deviceModel: string;
  facePhotos: FacePhoto[];
  isObsoleteSession: boolean;
  schoolUnits?: SchoolUnit[];
}

export interface SignAccountProfile {
  key: string;
  phoneNumber: string;
  displayName: string;
  account: Account;
  deviceCode: string;
  uniqueId: string;
  deviceModel: string;
  facePhotos: FacePhoto[];
  isSelf: boolean;
  isObsoleteSession: boolean;
}

export interface CourseActivitiesParam {
  courses: Course[];
  profileKey: string;
}

export interface SignPageParam {
  activity: SignActivity;
  defaultProfileKey: string;
  scannedValue?: string;
}

export interface Course {
  courseId: number;
  classId: number;
  courseName: string;
  teacherName: string;
  className: string;
  imageUrl: string;
  schools: string;
  isPreferred: boolean;
}

export interface FavoriteLocation {
  label: string;
  latitude: number;
  longitude: number;
  address: string;
}

export interface ClassLesson {
  courseId: number;
  classId: number;
  courseName: string;
  teacherName: string;
  location: string;
  dayOfWeek: number;
  startMinuteOfDay: number;
  endMinuteOfDay: number;
  weeks: string;
}

export interface ClassSchedule {
  firstWeekDate: number;
  fetchedAt: number;
  lessons: ClassLesson[];
}

export interface ActivityOpenRecord {
  classId: number;
  courseId: number;
  timestamp: number;
}

export interface SignStatistics {
  passwordCount: number;
  locationCount: number;
  qrCodeCount: number;
  photoCount: number;
  gestureCount: number;
  otherAccountCount: number;
}

export interface SignActivity {
  id: number;
  name: string;
  courseId: number;
  classId: number;
  courseName: string;
  startTime: number;
  endTime: number;
  status: number;
  userStatus: number;
  otherId: string;
  activeType: number;
  type: number;
  nameFour: string;
  ext: string;
}

export enum ActivityViewStatus {
  READY,
  SIGNED,
  ENDED
}

export interface AppSettings {
  isReminderEnabled: boolean;
  isImReminderEnabled: boolean;
  isPreferredOnly: boolean;
  refreshIntervalMinutes: number;
}
