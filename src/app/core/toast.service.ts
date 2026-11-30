import { Injectable, PLATFORM_ID, inject, signal } from '@angular/core';
import { isPlatformBrowser } from '@angular/common';

export interface Aviso { id: number; texto: string; tipo: 'ok' | 'error' | 'info'; }

const ERROR = /no se pudo|no se pudieron|error|debes|necesitas|no es v[aá]lida|solo se permiten|no tienes|indica|al menos|admite|m[aá]ximo|ya est[aá] registrado|demasiados|no cumple|inv[aá]lid/i;
const OK = /enviado|creada|publicado|recibido|[eé]xito|exitoso/i;

@Injectable({ providedIn: 'root' })
export class ToastService {
  avisos = signal<Aviso[]>([]);
  private contador = 0;

  constructor() {
    if (isPlatformBrowser(inject(PLATFORM_ID))) {
      // Los alert() de toda la app pasan a mostrarse como avisos propios
      window.alert = (msg?: any) => this.mostrar(String(msg ?? ''));
    }
  }

  mostrar(texto: string, tipo?: Aviso['tipo']) {
    const t = tipo ?? (ERROR.test(texto) ? 'error' : OK.test(texto) ? 'ok' : 'info');
    const id = ++this.contador;
    this.avisos.update(l => [...l, { id, texto, tipo: t }]);
    setTimeout(() => this.cerrar(id), Math.min(9000, 4000 + texto.length * 40));
  }

  cerrar(id: number) {
    this.avisos.update(l => l.filter(a => a.id !== id));
  }
}