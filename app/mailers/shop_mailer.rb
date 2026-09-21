class ShopMailer < ApplicationMailer
  def new_registration(shop, recipient)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)

    mail(
      to: recipient.email,
      subject: "Nova loja cadastrada - Versadelivery"
    )
  end

  def approved(shop)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)

    mail(
      to: @owner.email,
      subject: "Sua loja foi aprovada! - Versadelivery"
    )
  end

  def pix_key_otp(shop, otp_code)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)
    @otp_code = otp_code

    mail(
      to: @owner.email,
      subject: "Código de verificação para chave PIX - Versadelivery"
    )
  end
end
