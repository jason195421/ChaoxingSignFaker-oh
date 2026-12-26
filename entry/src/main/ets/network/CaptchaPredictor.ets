import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';
import {
  OnnxArkTSType,
  OnnxEnvironment,
  OnnxSession,
  OnnxTensor,
  OnnxValue,
  OnnxValueType
} from '@ohos/onnxruntime';
import { checkPredictable, Result, safeCall, safeCallOutcome } from '../common/Result';

interface SliderDetection {
  x: number;
  y: number;
  width: number;
  height: number;
  score: number;
}

const MODEL_INPUT_SIZE: number = 640;
const SCORE_THRESHOLD: number = 0.25;
const NMS_IOU_THRESHOLD: number = 0.45;
const EDGE_OFFSET: number = 4;

export class CaptchaPredictor {
  private static session: OnnxSession | null = null;
  private static isEnvironmentInitialized: boolean = false;

  static async predictSliderXOffset(context: common.Context, imageData: string): Promise<Result<number | null>> {
    return safeCall<number | null>(async (): Promise<number | null> => {
      const session: OnnxSession = await CaptchaPredictor.getSession(context);
      const imageBytes: Uint8Array = CaptchaPredictor.decodeImage(imageData);
      const imageBuffer: ArrayBuffer = imageBytes.buffer.slice(imageBytes.byteOffset,
        imageBytes.byteOffset + imageBytes.byteLength) as ArrayBuffer;
      const source: image.ImageSource = image.createImageSource(imageBuffer);
      let pixelMap: image.PixelMap | null = null;
      try {
        pixelMap = await source.createPixelMap({ desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
        const imageInfo: image.ImageInfo = await pixelMap.getImageInfo();
        const width: number = imageInfo.size.width;
        const height: number = imageInfo.size.height;
        checkPredictable(width > 0 && height > 0, 'captcha image is empty');
        const rowBytes: number = pixelMap.getBytesNumberPerRow();
        const pixelBuffer: ArrayBuffer = new ArrayBuffer(pixelMap.getPixelBytesNumber());
        await pixelMap.readPixelsToBuffer(pixelBuffer);
        const rgba: Uint8Array = new Uint8Array(pixelBuffer);
        const padSize: number = Math.max(width, height);
        const inputData: Float32Array = CaptchaPredictor.buildInput(rgba, width, height, rowBytes, padSize);
        const inputTensor: OnnxTensor = new OnnxTensor(inputData.buffer as ArrayBuffer,
          [1, 3, MODEL_INPUT_SIZE, MODEL_INPUT_SIZE], OnnxArkTSType.FLOAT);
        try {
          const inputNames: string[] = session.GetInputNames();
          const outputNames: string[] = session.GetOutputNames();
          checkPredictable(inputNames.length > 0 && outputNames.length > 0, 'captcha model has no input or output');
          const inputs: Record<string, OnnxValue> = {};
          inputs[inputNames[0]] = inputTensor;
          const runResult = session.Run(inputs);
          try {
            const outputValue: OnnxValue = runResult.GetValueByName(outputNames[0]);
            checkPredictable(outputValue.GetType() === OnnxValueType.TENSOR, 'captcha model returned a non-tensor');
            const outputTensor: OnnxTensor = outputValue as OnnxTensor;
            const output: Float32Array = new Float32Array(outputTensor.GetDataAsArrayBuffer());
            return CaptchaPredictor.selectSliderOffset(output, padSize);
          } finally {
            runResult.Close();
          }
        } finally {
          inputTensor.Close();
        }
      } finally {
        if (pixelMap !== null) {
          const pixelMapRef: image.PixelMap = pixelMap;
          await safeCallOutcome<void>(async (): Promise<void> => {
            await pixelMapRef.release();
          });
        }
        await safeCallOutcome<void>(async (): Promise<void> => {
          await source.release();
        });
      }
    });
  }

  private static async getSession(context: common.Context): Promise<OnnxSession> {
    if (CaptchaPredictor.session !== null && !CaptchaPredictor.session.IsClosed()) {
      return CaptchaPredictor.session;
    }
    if (!CaptchaPredictor.isEnvironmentInitialized) {
      OnnxEnvironment.InitEnvironment();
      CaptchaPredictor.isEnvironmentInitialized = true;
    }
    const modelBytes: Uint8Array = await context.resourceManager.getRawFileContent('captcha.ort');
    const modelData: Int8Array = new Int8Array(modelBytes.buffer, modelBytes.byteOffset, modelBytes.byteLength);
    CaptchaPredictor.session = OnnxEnvironment.CreateSessionFromBuffer(modelData);
    return CaptchaPredictor.session;
  }

  private static decodeImage(imageData: string): Uint8Array {
    const dataIndex: number = imageData.indexOf(',');
    const base64Data: string = dataIndex >= 0 ? imageData.substring(dataIndex + 1) : imageData;
    const helper: util.Base64Helper = new util.Base64Helper();
    return helper.decodeSync(base64Data);
  }

  private static buildInput(rgba: Uint8Array, width: number, height: number, rowBytes: number,
    padSize: number): Float32Array {
    const pixelCount: number = MODEL_INPUT_SIZE * MODEL_INPUT_SIZE;
    const inputData: Float32Array = new Float32Array(pixelCount * 3);
    for (let y = 0; y < MODEL_INPUT_SIZE; y++) {
      let sourceY: number = (y + 0.5) * padSize / MODEL_INPUT_SIZE - 0.5;
      sourceY = Math.max(0, Math.min(padSize - 1, sourceY));
      const y0: number = Math.floor(sourceY);
      const y1: number = Math.min(padSize - 1, y0 + 1);
      const yWeight: number = sourceY - y0;
      for (let x = 0; x < MODEL_INPUT_SIZE; x++) {
        let sourceX: number = (x + 0.5) * padSize / MODEL_INPUT_SIZE - 0.5;
        sourceX = Math.max(0, Math.min(padSize - 1, sourceX));
        const x0: number = Math.floor(sourceX);
        const x1: number = Math.min(padSize - 1, x0 + 1);
        const xWeight: number = sourceX - x0;
        const pixelIndex: number = y * MODEL_INPUT_SIZE + x;
        for (let channel = 0; channel < 3; channel++) {
          const topLeft: number = CaptchaPredictor.pixelChannel(rgba, x0, y0, width, height, rowBytes, channel);
          const topRight: number = CaptchaPredictor.pixelChannel(rgba, x1, y0, width, height, rowBytes, channel);
          const bottomLeft: number = CaptchaPredictor.pixelChannel(rgba, x0, y1, width, height, rowBytes, channel);
          const bottomRight: number = CaptchaPredictor.pixelChannel(rgba, x1, y1, width, height, rowBytes, channel);
          const top: number = topLeft + (topRight - topLeft) * xWeight;
          const bottom: number = bottomLeft + (bottomRight - bottomLeft) * xWeight;
          inputData[channel * pixelCount + pixelIndex] = (top + (bottom - top) * yWeight) / 255;
        }
      }
    }
    return inputData;
  }

  private static pixelChannel(rgba: Uint8Array, x: number, y: number, width: number, height: number,
    rowBytes: number, channel: number): number {
    if (x < 0 || y < 0 || x >= width || y >= height) {
      return 0;
    }
    return rgba[y * rowBytes + x * 4 + channel];
  }

  private static selectSliderOffset(output: Float32Array, padSize: number): number | null {
    checkPredictable(output.length > 0 && output.length % 5 === 0, 'captcha model output is invalid');
    const candidateCount: number = output.length / 5;
    const candidates: SliderDetection[] = [];
    for (let i = 0; i < candidateCount; i++) {
      const score: number = output[candidateCount * 4 + i];
      if (score < SCORE_THRESHOLD) {
        continue;
      }
      const width: number = output[candidateCount * 2 + i];
      const height: number = output[candidateCount * 3 + i];
      candidates.push({
        x: output[i] - width / 2,
        y: output[candidateCount + i] - height / 2,
        width: width,
        height: height,
        score: score
      });
    }
    const filtered: SliderDetection[] = CaptchaPredictor.nonMaxSuppression(candidates);
    if (filtered.length === 0) {
      return null;
    }
    let best: SliderDetection = filtered[0];
    for (let i = 1; i < filtered.length; i++) {
      if (filtered[i].score > best.score) {
        best = filtered[i];
      }
    }
    return Math.trunc(best.x * padSize / MODEL_INPUT_SIZE - EDGE_OFFSET + 0.5);
  }

  private static nonMaxSuppression(detections: SliderDetection[]): SliderDetection[] {
    const sorted: SliderDetection[] = detections.slice().sort((left: SliderDetection, right: SliderDetection): number =>
      right.score - left.score);
    const kept: SliderDetection[] = [];
    while (sorted.length > 0) {
      const current: SliderDetection = sorted.shift() as SliderDetection;
      kept.push(current);
      for (let i = sorted.length - 1; i >= 0; i--) {
        if (CaptchaPredictor.intersectionOverUnion(current, sorted[i]) > NMS_IOU_THRESHOLD) {
          sorted.splice(i, 1);
        }
      }
    }
    return kept;
  }

  private static intersectionOverUnion(left: SliderDetection, right: SliderDetection): number {
    const intersectWidth: number = Math.min(left.x + left.width, right.x + right.width) - Math.max(left.x, right.x);
    const intersectHeight: number = Math.min(left.y + left.height, right.y + right.height) - Math.max(left.y, right.y);
    if (intersectWidth <= 0 || intersectHeight <= 0) {
      return 0;
    }
    const intersection: number = intersectWidth * intersectHeight;
    const union: number = left.width * left.height + right.width * right.height - intersection;
    return union > 0 ? intersection / union : 0;
  }
}
