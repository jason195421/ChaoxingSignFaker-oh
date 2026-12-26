import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { CallOutcome, requirePredictable, runCatching, safeCallOutcome } from './Result';

export async function compressImage(uri: string, quality: number = 50): Promise<Uint8Array> {
  const outcome: CallOutcome<Uint8Array> = await safeCallOutcome<Uint8Array>(async (): Promise<Uint8Array> => {
    const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    let source: image.ImageSource | null = null;
    let pixelMap: image.PixelMap | null = null;
    let packer: image.ImagePacker | null = null;
    try {
      source = image.createImageSource(file.fd);
      pixelMap = await source.createPixelMap();
      packer = image.createImagePacker();
      const packed: ArrayBuffer = await packer.packing(pixelMap, { format: 'image/jpeg', quality: quality });
      return new Uint8Array(packed);
    } finally {
      const packerRef: image.ImagePacker | null = packer;
      if (packerRef !== null) {
        await safeCallOutcome<void>(async (): Promise<void> => {
          await packerRef.release();
        });
      }
      const pixelMapRef: image.PixelMap | null = pixelMap;
      if (pixelMapRef !== null) {
        await safeCallOutcome<void>(async (): Promise<void> => {
          await pixelMapRef.release();
        });
      }
      const sourceRef: image.ImageSource | null = source;
      if (sourceRef !== null) {
        await safeCallOutcome<void>(async (): Promise<void> => {
          await sourceRef.release();
        });
      }
      runCatching<void>(() => {
        fileIo.closeSync(file);
      });
    }
  });
  requirePredictable(outcome.isSuccess && outcome.data !== null, outcome.error);
  return outcome.data as Uint8Array;
}
