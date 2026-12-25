import { I18n } from './I18n';

export class ChaoxingPredictableException extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ChaoxingPredictableException';
  }
}

export class Result<T> {
  readonly isSuccess: boolean;
  readonly data: T | null;
  readonly error: string;

  private constructor(isSuccess: boolean, data: T | null, error: string) {
    this.isSuccess = isSuccess;
    this.data = data;
    this.error = error;
  }

  static ok<T>(data: T): Result<T> {
    return new Result<T>(true, data, '');
  }

  static failure<T>(error: string): Result<T> {
    return new Result<T>(false, null, error);
  }
}

export function errorMessageOf(error: Error): string {
  if (error === undefined || error === null) {
    return I18n.t('error_unknown');
  }
  const message: string = error.message;
  if (message !== undefined && message.length > 0) {
    return message;
  }
  const name: string = error.name;
  if (name !== undefined && name.length > 0) {
    return name;
  }
  return String(error);
}

export function runCatching<T>(action: () => T): Result<T> {
  try {
    return Result.ok<T>(action());
  } catch (error) {
    return Result.failure<T>(errorMessageOf(error as Error));
  }
}

export async function safeCall<T>(action: () => Promise<T>): Promise<Result<T>> {
  try {
    return Result.ok<T>(await action());
  } catch (error) {
    return Result.failure<T>(errorMessageOf(error as Error));
  }
}

export interface CallOutcome<T> {
  isSuccess: boolean;
  data: T | null;
  error: string;
  rawError: Error | null;
}

export async function safeCallOutcome<T>(action: () => Promise<T>): Promise<CallOutcome<T>> {
  try {
    const data: T = await action();
    return { isSuccess: true, data: data, error: '', rawError: null };
  } catch (error) {
    const rawError: Error = error as Error;
    return { isSuccess: false, data: null, error: errorMessageOf(rawError), rawError: rawError };
  }
}

export function requirePredictable(condition: boolean, message: string): void {
  if (!condition) {
    throw new ChaoxingPredictableException(message);
  }
}

export function checkPredictable(condition: boolean, message: string): void {
  if (!condition) {
    throw new ChaoxingPredictableException(message);
  }
}