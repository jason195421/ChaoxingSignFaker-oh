import { BusinessError } from '@kit.BasicServicesKit';

export function isScanCancelError(rawError: Error | null): boolean {
  if (rawError === null) {
    return false;
  }
  const businessError: BusinessError = rawError as BusinessError;
  if (businessError.code === 1000500002) {
    return true;
  }
  const message: string = rawError.message.toLowerCase();
  return message.includes('cancel');
}
