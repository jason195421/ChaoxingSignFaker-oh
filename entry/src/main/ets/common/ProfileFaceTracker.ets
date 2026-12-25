import { AppState } from './AppState';
import { FacePhoto } from '../model/Entities';
import { FacePhotoTracker } from '../network/ChaoxingSigners';

export class ProfileFaceTracker implements FacePhotoTracker {
  private readonly profileKey: string;

  constructor(profileKey: string) {
    this.profileKey = profileKey;
  }

  getPhotos(): FacePhoto[] {
    return AppState.getInstance().getFacePhotos(this.profileKey);
  }

  recordResult(objectId: string, isSuccess: boolean): void {
    AppState.getInstance().recordFacePhotoResult(this.profileKey, objectId, isSuccess);
  }
}
