import { common } from '@kit.AbilityKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { CallOutcome, safeCallOutcome } from './Result';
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

export function scanQrValue(context: common.Context): Promise<CallOutcome<string>> {
  const options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.QR_CODE],
    enableMultiMode: false,
    enableAlbum: true
  };
  return safeCallOutcome<string>(async (): Promise<string> => {
    const result = await scanBarcode.startScanForResult(context, options);
    return result.originalValue;
  });
}
