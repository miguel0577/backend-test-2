module Api
  module V1
    class UsersController < ApplicationController
      def index
        users = User.order(:id)
        render_success(users.as_json(only: %i[id name email department max_capacity_allowed is_admin]))
      end

      def show
        user = User.find(params[:id])
        render_success(user.as_json(only: %i[id name email department max_capacity_allowed is_admin]))
      end

      def create
        user = User.new(user_params)

        if user.save
          render_success(user.as_json(only: %i[id name email department max_capacity_allowed is_admin]), status: :created)
        else
          render_error(user.errors.full_messages)
        end
      end

      private

      def user_params
        params.require(:user).permit(:name, :email, :department, :max_capacity_allowed, :is_admin)
      end
    end
  end
end
