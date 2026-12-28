# frozen_string_literal: true

module EventSourcery
  module EventStore
    # Traps `TERM` and `INT` so that a subscription stops between events, not in
    # the middle of one.
    #
    # @see Subscription
    class SignalHandlingSubscriptionMaster
      # Installs the `TERM` and `INT` signal traps.
      def initialize
        @shutdown_requested = false
        setup_graceful_shutdown
      end

      # Throws `:stop` if the process has received `TERM` or `INT`. A
      # {Subscription} catches it and stops listening for events.
      #
      # @see Subscription#start
      def shutdown_if_requested
        throw :stop if @shutdown_requested
      end

      private

      def setup_graceful_shutdown
        %i[TERM INT].each do |signal|
          Signal.trap(signal) do
            @shutdown_requested = true
            wakeup_main_thread
          end
        end
      end

      # If the main thread happens to be sleeping when we receive the interrupt,
      # wake it up.
      #
      # Note: the main thread runs the signal trap, so calling
      # Thread.main.wakeup in the trap does nothing: the main thread is awake.
      # Instead, we start a new thread, which waits for the main thread to go
      # back to sleep and then wakes it up.
      def wakeup_main_thread
        Thread.fork do
          main_thread = Thread.main
          10.times do
            if main_thread.status == 'sleep'
              main_thread.wakeup
              break
            end
            sleep 0.01
          end
        end
      end
    end
  end
end
