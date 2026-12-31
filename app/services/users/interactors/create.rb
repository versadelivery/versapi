module Users
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, :shop_id, :group, :shop_ids, to: :context

      def call
        ApplicationRecord.transaction do
          target_group = resolve_group
          target_shop_ids = resolve_shop_ids(target_group)
          role_str = (params[:role] || "employee").to_s

          validate_role_and_shops!(role_str, target_group, target_shop_ids)

          user = User.new(
            params.merge(
              group_id: target_group.id,
              shop_id: target_shop_ids.first || shop_id || target_group.primary_shop&.id,
              role: role_str
            )
          )
          user.skip_default_membership = true
          user.save!

          sync_memberships!(user, target_group, target_shop_ids)
          context.user = user.reload
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def resolve_group
        return group if group.present?

        Shop.find(shop_id).group
      end

      def resolve_shop_ids(target_group)
        raw = shop_ids.nil? ? [ shop_id ].compact : Array(shop_ids)
        raw.reject(&:blank?).map(&:to_i).uniq
      end

      def validate_role_and_shops!(role_str, target_group, target_shop_ids)
        return if role_str == "owner"

        if target_shop_ids.empty?
          context.fail!(error: "Selecione ao menos uma loja para o usuário")
        end

        valid_count = target_group.shops.where(id: target_shop_ids).count
        if valid_count != target_shop_ids.size
          context.fail!(error: "Uma ou mais lojas selecionadas não pertencem a este grupo")
        end

        if role_str == "manager" && target_shop_ids.size != 1
          context.fail!(error: "Gerente deve estar vinculado a exatamente uma loja")
        end
      end

      def sync_memberships!(user, target_group, target_shop_ids)
        if user.owner?
          user.group_memberships.find_or_create_by!(group_id: target_group.id, role: :master)
        else
          target_shop_ids.each do |sid|
            user.shop_memberships.create!(
              shop_id: sid,
              role: user.role,
              permissions: user.employee? ? user.permissions : nil
            )
          end
        end
      end
    end
  end
end
