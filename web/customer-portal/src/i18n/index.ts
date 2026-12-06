import { cy } from './cy';
import { en } from './en';

const tables: Record<string, Record<string, string>> = { en, cy };

export function t(key: string, lang = document.documentElement.lang.startsWith('cy') ? 'cy' : 'en'): string {
  return tables[lang]?.[key] ?? en[key] ?? key;
}
