module Users
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :user_id, :params, :group, :shop, :shop_ids, to: :context

      def call
        return if user.blank?

        ApplicationRecord.transaction do
          target_group = group || user.group
          new_role = (params[:role].presence || user.role).to_s
          target_shop_ids = resolve_target_shop_ids(new_role)

          validate_role_and_shops!(new_role, target_group, target_shop_ids)

          update_attrs = params.to_h.symbolize_keys
          if new_role != "owner" && target_shop_ids.present? && !target_shop_ids.include?(user.shop_id)
            update_attrs[:shop_id] = target_shop_ids.first
          end

          user.update!(update_attrs)
          sync_memberships!(target_group, new_role, target_shop_ids)

          context.user = user.reload
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def user
        @user ||= User.find(user_id)
      end

      def resolve_target_shop_ids(new_role)
        return [] if new_role == "owner"

        if !shop_ids.nil?
          Array(shop_ids).reject(&:blank?).map(&:to_i).uniq
        else
          existing = user.shop_memberships.pluck(:shop_id)
          existing.any? ? existing : [ shop&.id || user.shop_id ].compact
        end
      end

      def validate_role_and_shops!(new_role, target_group, target_shop_ids)
        return if new_role == "owner"

        if target_shop_ids.empty?
          context.fail!(error: "Selecione ao menos uma loja para o usuário")
        end

        valid_count = target_group.shops.where(id: target_shop_ids).count
        if valid_count != target_shop_ids.size
          context.fail!(error: "Uma ou mais lojas selecionadas não pertencem a este grupo")
        end

        if new_role == "manager" && target_shop_ids.size != 1
          context.fail!(error: "Gerente deve estar vinculado a exatamente uma loja")
        end
      end

      def sync_memberships!(target_group, new_role, target_shop_ids)
        if new_role == "owner"
          user.shop_memberships.destroy_all
          user.group_memberships.find_or_create_by!(group_id: target_group.id, role: :master)
          return
        end

        # Demoted from master (or stays non-master)
        user.group_memberships.destroy_all

        # Remove memberships not in target_shop_ids (when shop_ids was explicitly controlled)
        user.shop_memberships.where.not(shop_id: target_shop_ids).destroy_all

        target_shop_ids.each do |sid|
          membership = user.shop_memberships.find_or_initialize_by(shop_id: sid)
          membership.role = new_role
          if new_role == "employee"
            membership.permissions = params.key?(:permissions) ? user.permissions : (membership.permissions || user.permissions)
          else
            membership.permissions = nil
          end
          membership.save!
        end
      end
    end
  end
end
