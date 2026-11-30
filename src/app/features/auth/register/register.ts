import { Component, inject, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../../../core/auth.service';
import { IncidenciaService } from '../../../core/incidencia.service';

@Component({
  selector: 'app-register',
  standalone: true,
  imports: [CommonModule, FormsModule, RouterLink],
  templateUrl: './register.html',
  styleUrl: './register.css'
})
export class RegisterComponent {
  private authService = inject(AuthService);
  private incService = inject(IncidenciaService);
  private router = inject(Router);

  nombre = '';
  apellido = '';
  email = '';
  password = '';
  errorMessage = signal('');
  isLoading = signal(false);

  async onSubmit() {
    if (this.isLoading()) return;
    this.errorMessage.set('');

    if (!this.nombre.trim() || !this.apellido.trim()) {
      this.errorMessage.set('Escribe tu nombre y apellido.');
      return;
    }
    if (this.password.length < 8) {
      this.errorMessage.set('La contraseña debe tener al menos 8 caracteres.');
      return;
    }

    this.isLoading.set(true);
    try {
      const { user, session } = await this.authService.register(
        this.nombre.trim(),
        this.apellido.trim(),
        this.email.trim(),
        this.password
      );

      // Con la confirmación de correo activada, un correo ya registrado no da error:
      // Supabase devuelve un usuario sin identidades
      if (user && user.identities?.length === 0) {
        this.errorMessage.set('Ese correo ya está registrado. Inicia sesión o usa otro correo.');
        return;
      }

      if (session) {
        // La cuenta quedó activa al instante (confirmación de correo desactivada)
        await this.incService.cargarSesion();
        alert('¡Cuenta creada! Ya iniciaste sesión.');
        this.router.navigate(['/mapa']);
      } else {
        alert('Cuenta creada. Te enviamos un correo para confirmarla: ábrelo y pulsa el enlace. Revisa también la carpeta de spam.');
        this.router.navigate(['/login']);
      }
    } catch (error: any) {
      this.errorMessage.set(this.traducir(error));
    } finally {
      this.isLoading.set(false);
    }
  }

  private traducir(e: any): string {
    const m = String(e?.message ?? '').toLowerCase();
    if (m.includes('already registered')) return 'Ese correo ya está registrado. Inicia sesión o usa otro correo.';
    if (m.includes('rate limit')) return 'Se enviaron demasiados correos en poco tiempo. Espera un rato e inténtalo de nuevo.';
    if (m.includes('password')) return 'La contraseña no cumple los requisitos (mínimo 8 caracteres).';
    if (m.includes('invalid')) return 'El correo no es válido.';
    return 'No se pudo crear la cuenta. Inténtalo de nuevo.';
  }
}