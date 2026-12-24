/**
 * SMS Service abstraction.
 * Currently wired to DummySmsService for local development/testing.
 * Swap in Twilio, MSG91, SNS, or Firebase Phone Auth later without touching routes!
 */
export interface SmsService {
  sendOtp(phone: string, code: string): Promise<{ provider: string; delivered: boolean }>;
  sendInvite(phone: string, senderName: string): Promise<{ provider: string; delivered: boolean }>;
}

class DummySmsService implements SmsService {
  async sendOtp(phone: string, code: string) {
    console.log(`[DUMMY SMS] OTP for ${phone}: ${code} (expires in 5 minutes)`);
    return { provider: 'dummy-sms', delivered: true };
  }

  async sendInvite(phone: string, senderName: string) {
    console.log(
      `[DUMMY SMS] Invite to ${phone}: "${senderName} invited you to Candy Messenger!"`,
    );
    return { provider: 'dummy-sms', delivered: true };
  }
}

export const smsService: SmsService = new DummySmsService();
