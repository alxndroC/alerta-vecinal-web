import { Component, inject } from '@angular/core';
import { ToastService } from './toast.service';

@Component({
  selector: 'app-toast',
  standalone: true,
  template: `
    <div class="fixed bottom-6 left-1/2 -translate-x-1/2 z-[3000] flex flex-col gap-2 w-[min(92vw,420px)] pointer-events-none" aria-live="polite">
      @for (a of toast.avisos(); track a.id) {
        <div role="status"
             class="pointer-events-auto flex items-start gap-3 rounded-xl border bg-white shadow-lg p-4 text-sm text-slate-700"
             [class.border-teal-300]="a.tipo !== 'error'"
             [class.border-rose-300]="a.tipo === 'error'">
          <span class="text-lg leading-none">{{ a.tipo === 'ok' ? '✅' : a.tipo === 'error' ? '⚠️' : 'ℹ️' }}</span>
          <span class="flex-1 whitespace-pre-line">{{ a.texto }}</span>
          <button (click)="toast.cerrar(a.id)" aria-label="Cerrar" class="text-slate-400 hover:text-slate-700">✕</button>
        </div>
      }
    </div>
  `
})
export class ToastComponent {
  toast = inject(ToastService);
}