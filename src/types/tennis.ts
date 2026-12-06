export type SurfaceType = 'saibro' | 'rapida' | 'grama' | 'coberta';

export type BookingStatus = 'confirmed' | 'completed' | 'cancelled' | 'blocked';

export type PaymentStatus = 'pending' | 'paid';

export interface Court {
  id: string;
  name: string;
  surface: SurfaceType;
  hourlyPrice: number;
  isIndoor: boolean;
  hasLighting: boolean;
  imageUrl: string;
  description: string;
  isActive: boolean;
  openHour: number;
  closeHour: number;
}

export interface Booking {
  id: string;
  courtId: string;
  courtName: string;
  clientName: string;
  clientPhone: string;
  date: string;
  startHour: number;
  endHour: number;
  totalPrice: number;
  status: BookingStatus;
  paymentStatus: PaymentStatus;
  createdAt: string;
  notes?: string;
  blockedReason?: string;
}

export interface ClientProfile {
  name: string;
  phone: string;
}

export type UserRole = 'client' | 'owner';

export interface ReportFilter {
  dateRange: 'today' | '7days' | '30days' | 'all' | 'custom';
  startDate?: string;
  endDate?: string;
  courtId?: string;
  status?: BookingStatus | 'all';
}
