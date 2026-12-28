# frozen_string_literal: true

module EventSourcery
  # Converts an event's body when the event is created, using the serializer
  # registered for each value's class.
  #
  # Serializers are looked up by the value's exact class, so a subclass (of
  # `Hash`, for example) doesn't use its parent's serializer. Values with no
  # serializer are left unchanged.
  class EventBodySerializer
    # Serializes the given event body with the configured or the given
    # serializer.
    #
    # @param event_body [Object] event body to be serialized
    # @param serializer [#serialize] Optional. Serializer to be used. Defaults
    #   to {Config#event_body_serializer}.
    # @return [Object] the serialized body
    def self.serialize(event_body,
                       serializer: EventSourcery.config.event_body_serializer)
      serializer.serialize(event_body)
    end

    # Creates a serializer with no registered types, which leaves every value
    # unchanged.
    def initialize
      @serializers = Hash.new(IdentitySerializer)
    end

    # Registers a serializer (an object or a block) for values of the given
    # class.
    #
    # @param type [Class] the class whose values the serializer converts
    # @param serializer [#call] Optional. Called with the value, and a block
    #   that serializes nested values.
    # @param block_serializer [Proc] Optional. Used when no `serializer` is
    #   given.
    # @return [EventBodySerializer] self, so that calls can be chained
    def add(type, serializer = nil, &block_serializer)
      @serializers[type] = serializer || block_serializer
      self
    end

    # Serializes the given value with the serializer registered for its class.
    #
    # @param object [Object] the value to be serialized
    # @return [Object] the serialized value
    def serialize(object)
      serializer = @serializers[object.class]
      serializer.call(object, &method(:serialize))
    end

    # Default serializer for hashes: stringifies keys and serializes values.
    module HashSerializer
      def self.call(hash, &serialize)
        hash.each_with_object({}) do |(key, value), memo|
          memo[key.to_s] = serialize.call(value)
        end
      end
    end

    # Default serializer for arrays: serializes each element.
    module ArraySerializer
      def self.call(array, &serialize)
        array.map(&serialize)
      end
    end

    # Serializer for values of any unregistered class: returns them unchanged.
    module IdentitySerializer
      def self.call(object)
        object
      end
    end
  end
end
