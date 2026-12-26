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
  isPreferredOnly: boolean;
  refreshIntervalMinutes: number;
}
