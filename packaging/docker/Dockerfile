FROM gcr.io/distroless/static-debian13:nonroot
ARG TARGETARCH

COPY --chmod=0755 ${TARGETARCH}/grom /usr/local/bin/grom
COPY --chown=65532:65532 state/ /var/lib/grom/

USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/grom"]
CMD ["--config", "/etc/grom/config.yaml"]
